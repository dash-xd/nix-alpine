{
  description = "Generic Nix-Alpine composition and qualification kernel";

  outputs = { self }: {
    lib = {
      composition = ./lib/composition.nix;
      qualification = ./lib/qualification.nix;
      oci = ./lib/oci.nix;
    };
  };
}
