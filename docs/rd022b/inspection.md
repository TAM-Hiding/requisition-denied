# Inspecting a bolted assembly

Press **F3** and point at a component. The first two rows identify the hit component and the body that Jolt simulates. Multiple logical components can share the same physical body. From the operator seat the overlay inspects the seat's assembly.

The next row gives combined rigid-body mass, island member count, installed Uni-Bolts and distinct fixed supports. Two bolts entering the same fixed floor count as two fasteners and one anchor. The mass excludes fixed world geometry. Cyan crosses show both ends of component-to-component bolts. Amber crosses identify a joint with an endpoint on fixed structure. Only the selected assembly is marked. The endpoint mesh follows the assembly during motion. Press F3 again to hide it.

During handling, check the manipulation, contact and release information. When attached to the crane, read individual leg tension in newtons and the resultant in kilonewtons. Ownership, a fixed support, a frozen root and a verified upward obstruction have different messages. A sleeping free assembly can still be rigged.

The view reads the existing fastening graph and does not create colliders, move members, detach rigging or change fasteners. The endpoint mesh rebuilds when selection, topology or installed bolt count changes. The rig readout refreshes five times per simulated second.

![F3 shows a custom vehicle's 17 components, 21 bolts, 283.2 kg combined mass and zero fixed supports. Cyan crosses mark the installed endpoints.](inspection.webp)
