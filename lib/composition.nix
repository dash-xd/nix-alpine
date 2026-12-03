{ lib }:
let
  unique = field: values:
    let
      names = map (value: value.name or (throw "${field}: missing name") ) values;
      duplicates = lib.filter (name: lib.count (item: item == name) names > 1) names;
    in if duplicates != []
       then throw "${field}: duplicate names: ${lib.concatStringsSep ", " (lib.unique duplicates)}"
       else values;
in {
  mkComponent = args: args // {
    name = args.name or (throw "component name is required");
    services = args.services or {};
    outputs = args.outputs or [];
    revision = args.revision or null;
    repository = args.repository or null;
  };

  mkProfile = args:
    let
      parent = args.parent or null;
      components = unique "profile components" ((if parent == null then [] else parent.components or []) ++ (args.components or []));
      services = lib.foldl' (result: component: result // (component.services or {})) {} components;
    in {
      name = args.name or (throw "profile name is required");
      parent = if parent == null then null else parent.name;
      inherit components services;
      policies = (if parent == null then [] else parent.policies or []) ++ (args.policies or []);
      runtimeEngine = args.runtimeEngine or "podman";
    };

  mkManifest = { profile, system, adapter ? "podman" }:
    {
      schema = 1;
      profile = profile.name;
      parent = profile.parent;
      architecture = system;
      runtimeAdapter = adapter;
      components = map (component: {
        name = component.name;
        repository = component.repository or null;
        revision = component.revision or null;
        inputs = component.inputs or {};
        outputs = component.outputs or [];
      }) profile.components;
      services = lib.mapAttrsToList (name: service: {
        inherit name;
        image = service.image or null;
        archive = service.archive or null;
        requires = service.requires or [];
        mounts = service.mounts or [];
        checks = service.checks or [];
      }) profile.services;
      policies = profile.policies;
    };
}
