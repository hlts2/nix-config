# Declarative disk layout for the tart VM.
#
# Inside the guest the disk is /dev/vda, but provisioning runs from a builder VM
# where it is attached as a second drive. The device is therefore a parameter:
# the flake exposes this file as `diskoConfigurations.tart-hermes`, so provisioning can
# run `disko --flake .#tart-hermes --argstr device /dev/vdb`.
{
  device ? "/dev/vda",
  ...
}:

{
  disko.devices.disk.main = {
    inherit device;
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };
}
