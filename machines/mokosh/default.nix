let
  facts = {
    ifname = "eth0";
  };
in
{
  imports = [
    (import ./configuration.nix facts)
    ./workloads.nix
  ];
}
