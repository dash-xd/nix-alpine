{ pkgs }:

/* Standard output names for a consuming composition flake. The flake owns the
   actual checks; this helper only supplies the common profile vocabulary. */
{ profileName, manifest, static, runtime, oci ? null, coreos ? null, all ? null }:
let
  disabledCoreos = pkgs.writeShellScriptBin "${profileName}-coreos-disabled" ''
    echo "COREOS_QUALIFICATION=disabled; set QUALIFY_COREOS=1 to enable" >&2
    exit 2
  '';
  allOutput = if all != null then all else pkgs.writeShellScriptBin "${profileName}-all" ''
    ${static}/bin/*
    ${runtime}/bin/*
    if [ "''${QUALIFY_COREOS:-0}" = 1 ]; then ${if coreos == null then disabledCoreos else coreos}/bin/*; fi
  '';
in {
  "${profileName}-manifest" = manifest;
  "${profileName}-static" = static;
  "${profileName}-runtime" = runtime;
  "${profileName}-oci" = if oci == null then manifest else oci;
  "${profileName}-coreos" = if coreos == null then disabledCoreos else coreos;
  "${profileName}-all" = allOutput;
}
