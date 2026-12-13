class_name WorldSaveFile
extends RefCounted
## Publication uses a kernel lock. A terminated process automatically releases it.
const DURABILITY_WARNING := "Save was published but the filesystem could not confirm durability."
const LIMIT := 64 * 1024 * 1024

static func read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "Cannot open world save." if FileAccess.file_exists(path) else "No saved world yet."}
	if file.get_length() > LIMIT:
		return {"ok": false, "error": "World save exceeds the supported size."}
	var raw := file.get_as_text()
	# Format v1 puts the pretty-printed payload between one header and one
	# closing line. Verify its exact UTF-8 bytes before decoding any numbers.
	var header_end := raw.find("\n")
	if header_end < 0 or not raw.ends_with("\n}\n"):
		return {"ok":false, "error":"Invalid or incomplete world save."}
	var parser := JSON.new()
	if parser.parse(raw) != OK or not parser.data is Dictionary:
		return {"ok":false, "error":"Invalid world JSON at line %d." % (parser.get_error_line() + 1)}
	var envelope: Dictionary = parser.data
	var payload := raw.substr(header_end + 1, raw.length() - header_end - 4)
	if not envelope.get("world") is Dictionary or not envelope.get("sha256") is String or raw.left(header_end) != header(envelope.sha256):
		return {"ok":false, "error":"Missing or malformed world integrity header."}
	if payload.sha256_text() != envelope.sha256:
		return {"ok":false, "error":"World save integrity check failed."}
	return {"ok":true, "data":envelope.world}

static func header(digest: String) -> String:
	return '{"sha256":"%s","world":' % digest

static func encode(data: Dictionary) -> String:
	var payload := JSON.stringify(data, "\t", true, true)
	return header(payload.sha256_text()) + "\n" + payload + "\n}\n"

static func publish(path: String, data: Dictionary, original: String, preserve: bool, validator: Callable) -> String:
	var dest := ProjectSettings.globalize_path(path)
	var temporary := dest + "." + Crypto.new().generate_random_bytes(12).hex_encode() + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return "Cannot create a temporary save in " + dest.get_base_dir()
	var written := file.store_string(encode(data))
	file.flush()
	var error := file.get_error()
	file.close()
	var issue := ""
	if not written or error != OK:
		issue = "Could not write complete save."
	else:
		var staged := read(temporary)
		issue = validator.call(staged.data) if staged.ok else staged.error
	if issue.is_empty():
		var output := []
		var result := -1
		match OS.get_name():
			"Linux":
				var args := PackedStringArray(["-n", "-E", "75", dest + ".lock", "sh", ProjectSettings.globalize_path("res://packaging/linux/publish-world"), dest, temporary, original, "yes" if preserve else "no"])
				result = OS.execute("flock", args, output, true)
			"Windows":
				result = _publish_windows(dest, temporary, original, preserve, output)
		if result in [73, 75]:
			issue = "Another save is in progress or changed the checkpoint. Try again."
		elif result == 74:
			issue = DURABILITY_WARNING
		elif result != 0 or FileAccess.file_exists(temporary):
			if not output.is_empty():
				push_warning("World publication failed (%d): %s" % [result, str(output[0]).strip_edges().left(512)])
			issue = "Could not publish the world save in " + dest.get_base_dir()
	for scratch in [temporary, temporary + ".previous"]:
		if FileAccess.file_exists(scratch):
			DirAccess.remove_absolute(scratch)
	return issue

# Keep the helper in the project script so Windows exports don't need a loose
# shell script. Only the base64 JSON argument varies. No path becomes shell code.
static func _publish_windows(dest: String, temporary: String, original: String, preserve: bool, output: Array) -> int:
	var system_root := OS.get_environment("SystemRoot")
	if not system_root.is_absolute_path():
		return -1
	var shell := system_root.path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	var request := JSON.stringify({"primary":dest, "stage":temporary, "original":original, "preserve":preserve})
	var script := WINDOWS_PUBLISH % Marshalls.raw_to_base64(request.to_utf8_buffer())
	# Windows PowerShell's command-line transport for nested quotes is UTF-16LE.
	var command := Marshalls.raw_to_base64(script.to_utf16_buffer())
	return OS.execute(shell, ["-NoProfile", "-NonInteractive", "-EncodedCommand", command], output, true)

const WINDOWS_PUBLISH := """
$ErrorActionPreference = 'Stop'
$job = ConvertFrom-Json -InputObject ([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('%s')))
Add-Type -Namespace Facility -Name Checkpoint -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("kernel32.dll", CharSet=System.Runtime.InteropServices.CharSet.Unicode, ExactSpelling=true, SetLastError=true)]
public static extern bool MoveFileExW(string source, string destination, int flags);
'@

function Publish-Stage($source, $destination, $replace) {
    $stream = [IO.File]::Open($source, 'Open', 'ReadWrite', 'None')
    try { $stream.Flush($true) } finally { $stream.Dispose() }
    # Same directory, WRITE_THROUGH and optionally REPLACE_EXISTING. Never
    # permit a cross-volume copy/delete or unlink the old destination first.
    $flags = 8
    if ($replace) { $flags = 9 }
    if (![Facility.Checkpoint]::MoveFileExW($source, $destination, $flags)) {
        throw [ComponentModel.Win32Exception]::new([Runtime.InteropServices.Marshal]::GetLastWin32Error())
    }
}

try {
    $lock = [IO.File]::Open($job.primary + '.lock', 'OpenOrCreate', 'ReadWrite', 'None')
} catch [IO.IOException] {
    if (($_.Exception.GetBaseException().HResult -band 65535) -eq 32) { exit 75 }
    throw
}
try {
    $actual = 'missing'
    try {
        $current = [IO.File]::OpenRead($job.primary)
    } catch [IO.FileNotFoundException] {
        $current = $null
    }
    if ($null -ne $current) {
        try {
            $sha = [Security.Cryptography.SHA256]::Create()
            try { $actual = [BitConverter]::ToString($sha.ComputeHash($current)).Replace('-', '') }
            finally { $sha.Dispose() }
        } finally { $current.Dispose() }
    }
    if ($actual -ne $job.original) { exit 73 }
    if ($job.preserve) {
        $previous = $job.stage + '.previous'
        [IO.File]::Copy($job.primary, $previous, $false)
        Publish-Stage $previous ($job.primary + '.bak') $true
    }
    Publish-Stage $job.stage $job.primary ($actual -ne 'missing')
} finally { $lock.Dispose() }
exit 0
"""
