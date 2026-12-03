# Nix-Alpine composition kernel

The kernel is domain-neutral. A consuming flake supplies components, profiles,
policies, and profile-specific outputs. `mkComponent`, `mkProfile`, and
`mkManifest` provide the generic contracts; `qualification.nix` standardizes
the profile output family; `oci.nix` provides a declared
output adapter; and the Makefile invokes those outputs without naming
application services.

`compose-add` and `compose-profile` validate a caller's component flake and
profile selection; they do not mutate a hidden composition database. The
consuming flake remains the single source of truth, which keeps local `path:`
inputs and qualified immutable inputs on the same interface.

The consuming flake must expose `<profile>-manifest`, `<profile>-all`,
`<profile>-static`, `<profile>-runtime`, `<profile>-oci`, and
`<profile>-coreos`. The OCI output may initially be an immutable export
manifest; component flakes provide the actual image bytes. CoreOS is never run unless
`QUALIFY_COREOS=1` is explicitly supplied.

Runtime credentials are contracts only. Values must be supplied at runtime
through a private file or environment and must never enter a derivation,
manifest, OCI archive, or cache.
