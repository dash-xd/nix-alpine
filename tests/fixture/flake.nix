{
  description = "Application-independent composition contract fixture";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/c555305170f8bdcc9d420912c04cdf3d6d61d08c";
  outputs = { self, nixpkgs }:
    let
      system = "aarch64-linux";
      pkgs = import nixpkgs { inherit system; };
      kernel = import ../../lib/composition.nix { inherit (pkgs) lib; };
      producer = kernel.mkComponent {
        name = "producer";
        artifacts.payload = pkgs.writeText "producer-payload" "fixture-producer";
        services.producer.artifact = "payload";
      };
      consumer = kernel.mkComponent {
        name = "consumer";
        artifacts.payload = pkgs.writeText "consumer-payload" "fixture-consumer";
        services.consumer = { artifact = "payload"; requires = [ "producer" ]; };
      };
      parent = kernel.mkProfile { name = "parent"; components = [ producer ]; };
      profile = kernel.extendProfile parent { name = "fixture"; components = [ consumer ]; };
      fails = value: !(builtins.tryEval (builtins.deepSeq value true)).success;
      manifest = pkgs.writeText "fixture-manifest.json" (builtins.toJSON (kernel.mkManifest { inherit profile system; }));
      static = pkgs.writeShellApplication {
        name = "fixture-static";
        runtimeInputs = [ pkgs.jq ];
        text = ''
          jq -e '.parent == "parent" and ([.services[].name] == ["producer","consumer"])' ${manifest}
          test "$(cat ${producer.artifacts.payload})" = fixture-producer
          test "$(cat ${consumer.artifacts.payload})" = fixture-consumer
        '';
      };
      image = pkgs.dockerTools.buildLayeredImage {
        name = "localhost/composition-fixture";
        tag = "qualified";
        contents = [ pkgs.busybox ];
        config.Cmd = [ "/bin/echo" "fixture-image" ];
      };
      archive = import ../../lib/oci.nix { inherit pkgs; } {
        name = "fixture"; inherit image; format = "docker-archive";
        archive = "fixture.tar.gz";
      };
      outputs = import ../../lib/qualification.nix { inherit pkgs; } {
        profileName = "fixture";
        inherit manifest static;
        artifacts = profile.artifacts;
      };
      negatives =
        assert fails (kernel.mkProfile { name = "duplicate"; components = [ producer producer ]; });
        assert fails (kernel.mkProfile { name = "conflict"; components = [ producer (producer // { name = "other"; }) ]; });
        assert fails (kernel.mkProfile { name = "missing"; components = [ consumer ]; });
        assert fails (kernel.mkProfile { name = "cycle"; components = [ { name = "cycle"; services.a.requires = [ "b" ]; services.b.requires = [ "a" ]; } ]; });
        assert fails (kernel.mkManifest { inherit system; profile = kernel.mkProfile { name = "invalid"; components = [ { name = "invalid"; artifacts.bad = "not a derivation"; } ]; }; });
        assert !(outputs ? fixture-oci);
        assert !(outputs ? fixture-runtime);
        pkgs.runCommand "fixture-negative-contracts" {} "touch $out";
    in {
      packages.${system} = outputs // {
        default = producer.artifacts.payload;
        fixture-image = archive.output;
        fixture-directory = pkgs.runCommand "fixture-directory" {} ''
          mkdir -p "$out"
          cp ${producer.artifacts.payload} "$out/producer"
          cp ${consumer.artifacts.payload} "$out/consumer"
        '';
      };
      checks.${system} = { inherit negatives; positive = pkgs.runCommand "fixture-positive-contracts" {} ''
        ${static}/bin/fixture-static
        touch "$out"
      ''; };
    };
}
