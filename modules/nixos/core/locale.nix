{ lib, ... }:

{
  time.timeZone = "Asia/Tokyo";
  i18n.defaultLocale = lib.mkDefault "en_US.UTF-8";
  console.keyMap = "jp106";
}
