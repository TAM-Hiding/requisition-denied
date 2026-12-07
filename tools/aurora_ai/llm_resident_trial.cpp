// Developer measurement only. Compile against the same b6780 headers as the
// installed libllama. One fixed-width, private pipe frame in flight per job.
#include "llama.h"
#include <iostream>
#include <memory>
#include <string>
#include <vector>

using Sampler = std::unique_ptr<llama_sampler, decltype(&llama_sampler_free)>;
static bool complete(llama_context *ctx, const llama_vocab *vocab,
                     const std::string &prompt, const std::string &grammar, std::string &out) {
    int n = -llama_tokenize(vocab, prompt.data(), prompt.size(), nullptr, 0, true, true);
    if (n < 1 || n + 96 > 1024) return false;
    std::vector<llama_token> tokens(n);
    if (llama_tokenize(vocab, prompt.data(), prompt.size(), tokens.data(), n, true, true) != n) return false;
    llama_memory_clear(llama_get_memory(ctx), true);
    Sampler chain(llama_sampler_chain_init(llama_sampler_chain_default_params()), llama_sampler_free);
    auto *constraints = llama_sampler_init_grammar(vocab, grammar.c_str(), "root");
    if (!constraints) return false;
    llama_sampler_chain_add(chain.get(), constraints);
    llama_sampler_chain_add(chain.get(), llama_sampler_init_top_k(40));
    llama_sampler_chain_add(chain.get(), llama_sampler_init_top_p(0.85f, 1));
    llama_sampler_chain_add(chain.get(), llama_sampler_init_temp(0.65f));
    llama_sampler_chain_add(chain.get(), llama_sampler_init_dist(23));
    auto batch = llama_batch_get_one(tokens.data(), n);
    llama_token token;
    for (int i = 0; i < 96; ++i) {
        if (llama_decode(ctx, batch)) return false;
        token = llama_sampler_sample(chain.get(), ctx, -1);
        if (llama_vocab_is_eog(vocab, token)) return true;
        char piece[256];
        int length = llama_token_to_piece(vocab, token, piece, sizeof(piece), 0, true);
        if (length < 0 || out.size() + length > 1024) return false;
        out.append(piece, length);
        batch = llama_batch_get_one(&token, 1);
    }
    return false;
}

int main(int argc, char **argv) {
    if (argc != 3) return 1;
    ggml_backend_load_all_from_path(argv[2]);
    auto params = llama_model_default_params();
    params.n_gpu_layers = 0;
    auto *model = llama_model_load_from_file(argv[1], params);
    if (!model) return 1;
    auto cp = llama_context_default_params();
    cp.n_ctx = cp.n_batch = 1024;
    cp.n_threads = cp.n_threads_batch = 2;
    auto *ctx = llama_init_from_model(model, cp);
    if (!ctx) return 1;
    std::cout << "ready" << std::endl;
    int status = 0;
    for (int jobs = 0; jobs < 4; ++jobs) {
        unsigned int p, g;
        if (!(std::cin >> p >> g)) break;
        if (std::cin.get() != '\n' || p > 8192 || g > 8192) { status = 2; break; }
        std::string prompt(p, ' '), grammar(g, ' '), result;
        if (!std::cin.read(prompt.data(), p) || !std::cin.read(grammar.data(), g) ||
            !complete(ctx, llama_model_get_vocab(model), prompt, grammar, result)) { status = 2; break; }
        std::cout << result << std::endl;
    }
    llama_free(ctx);
    llama_model_free(model);
    return status;
}
