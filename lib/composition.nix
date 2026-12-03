{ lib }:
let
  unique = field: values:
    let
      names = map (value: value.name or (throw "${field}: missing name")) values;
      duplicates = lib.filter (name: lib.count (item: item == name) names > 1) names;
    in if duplicates != []
       then throw "${field}: duplicate names: ${lib.concatStringsSep ", " (lib.unique duplicates)}"
       else values;

  validName = name:
    if builtins.isString name && builtins.match "[a-zA-Z0-9][a-zA-Z0-9._-]*" name != null
    then name else throw "invalid component, service or profile name";

  mergeServices = components:
    lib.foldl' (result: component:
      let
        incoming = component.services;
        conflicts = lib.intersectLists (builtins.attrNames result) (builtins.attrNames incoming);
      in if conflicts != [] then
        throw "duplicate services: ${lib.concatStringsSep ", " conflicts}"
      else result // incoming
    ) {} components;

  dependencyOrder = services:
    let
      visit = stack: done: name:
        if builtins.elem name stack then
          throw "service dependency cycle: ${lib.concatStringsSep " -> " (stack ++ [ name ])}"
        else if builtins.elem name done then done
        else if !(builtins.hasAttr name services) then
          throw "missing service dependency: ${name}"
        else
          (lib.foldl' (visit (stack ++ [ name ])) done (services.${name}.requires or [])) ++ [ name ];
    in lib.foldl' (visit []) [] (builtins.attrNames services);

  mkComponent = args:
    let
      artifacts = args.artifacts or {};
      validated = lib.mapAttrs (name: value:
        if lib.isDerivation value then value
        else throw "component artifact ${name} must be a derivation"
      ) artifacts;
      services = lib.mapAttrs (name: service:
        builtins.seq (validName name) (
          if service ? artifact && !(builtins.hasAttr service.artifact validated)
          then throw "service ${name} references missing component artifact"
          else service // lib.optionalAttrs (service ? artifact) {
            derivation = validated.${service.artifact};
          }
        )
      ) (args.services or {});
    in args // {
      name = validName (args.name or (throw "component name is required"));
      inherit services;
      artifacts = validated;
      outputs = args.outputs or [];
      revision = args.revision or null;
      repository = args.repository or null;
    };

  mkProfile = args:
    let
      components = unique "profile components" (map mkComponent (args.components or []));
      services = mergeServices components;
      order = dependencyOrder services;
    in builtins.deepSeq order {
      name = validName (args.name or (throw "profile name is required"));
      parent = args.parentName or null;
      inherit components services order;
      artifacts = lib.concatMap (component: builtins.attrValues component.artifacts) components;
      policies = args.policies or [];
      runtimeEngine = args.runtimeEngine or "podman";
    };
in {
  inherit mkComponent mkProfile;

  extendProfile = parent: args: mkProfile (args // {
    parentName = parent.name;
    components = parent.components ++ (args.components or []);
    policies = lib.unique (parent.policies ++ (args.policies or []));
    runtimeEngine = args.runtimeEngine or parent.runtimeEngine;
  });

  mkManifest = { profile, system, adapter ? profile.runtimeEngine }:
    {
      schema = 1;
      profile = profile.name;
      parent = profile.parent;
      architecture = system;
      runtimeAdapter = adapter;
      components = map (component: {
        inherit (component) name repository revision outputs;
        inputs = component.inputs or {};
        artifacts = lib.mapAttrs (_: value: toString value) component.artifacts;
      }) profile.components;
      services = map (name:
        let service = profile.services.${name};
        in {
          inherit name;
          image = service.image or null;
          archive = service.archive or null;
          requires = service.requires or [];
          mounts = service.mounts or [];
          checks = service.checks or [];
        } // lib.optionalAttrs (service ? derivation) {
          storeOutput = toString service.derivation;
        }
      ) profile.order;
      policies = profile.policies;
    };
}
