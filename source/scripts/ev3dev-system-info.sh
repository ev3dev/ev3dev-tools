#!/usr/bin/env bash

FORMAT_MARKDOWN="false"
case "$1" in
  -h|--help)
    echo "ev3dev system info tool. Prints common platform information for use in reporting issues."
    echo "Use \"ev3dev-sysinfo -m\" to format for GitHub markdown"
    exit
    ;;
  -m|--markdown)
    FORMAT_MARKDOWN=true
    ;;
esac

get_ev3dev_release() {
  if [ -e /etc/ev3dev-release ]; then
    head -n 1 -q /etc/ev3dev-release
  else
    echo "** Pre-2016 release **"
  fi
}

get_package_version () {
  target_line=$(dpkg-query -s "$1" | grep -m1 ^Version)
  echo "${target_line##*: }"
}

get_bluetooth_version () {
  hciconfig -a | grep -o 'HCI Version: [[:digit:]]\.[[:digit:]]' \
    | cut -c 14-
}

get_device_tree_value () {
  # the values end with a null character
  tr -d '\0' < "/proc/device-tree/$1"
}

print_not_readable () {
  if [ "$(id -u)" = 0 ]; then
    echo "unknown"
  else
    echo "(only shown with sudo)"
  fi
}

get_hardware_revision () {
  # The revision is a 4-bit number, with one GPIO for each bit. The board-info driver
  # uses these GPIOs, so other programs can only see them in debugfs. When we remove
  # that driver, read them from /dev/gpiochip0 instead.
  local file=/sys/kernel/debug/gpio revision=0 gpio
  if [ ! -r "$file" ]; then
    print_not_readable
    return
  fi
  for gpio in 74 50 52 53; do # highest bit first
    case "$(grep "gpio-$gpio .*|hw-id " "$file")" in
      *" hi "*) revision=$((revision * 2 + 1)) ;;
      *" lo "*) revision=$((revision * 2)) ;;
      *) echo "unknown"; return ;;
    esac
  done
  echo "$revision"
}

get_rom_revision () {
  # This part of the EEPROM starts with the revision and its bitwise complement.
  # Revision 3 does not have them. U-Boot checks it the same way.
  local file=$(echo /sys/bus/nvmem/devices/*/cells/hw-id@*) revision complement
  if [ ! -r "$file" ]; then
    print_not_readable
    return
  fi
  read -r revision complement < <(od -An -tu1 -N2 "$file")
  if [ $((revision ^ complement)) = 255 ]; then
    echo "$revision"
  else
    echo 3
  fi
}

print_val() {
  printf "%-20s%s\n" "$1: " "$2"
}

print_fence_if_markdown() {
  if [ "$FORMAT_MARKDOWN" = "true" ]; then
    echo '```'
  fi
}

print_title_if_markdown() {
  if [ "$FORMAT_MARKDOWN" = "true" ]; then
    echo "**System info (from \`ev3dev-sysinfo\`)**"
  fi
}

print_copy_line_if_markdown() {
  if [ "$FORMAT_MARKDOWN" = "true" ]; then
    echo "<!-- Copy everything between these lines -->"
  fi
}

print_copy_line_if_markdown
print_title_if_markdown
print_fence_if_markdown

print_val "Image file" "$(get_ev3dev_release)"
print_val "Kernel version" "$(uname -r)"
print_val "Brickman" "$(get_package_version brickman)"
print_val $(lscpu | grep BogoMIPS | cut --field="1-2" --delimiter=":" --output-delimiter=" ")
print_val "Bluetooth" "$(get_bluetooth_version)"
print_val "Model" "$(get_device_tree_value model)"
print_val "Serial number" "$(get_device_tree_value serial-number)"
print_val "Hardware revision" "$(get_hardware_revision)"
print_val "ROM revision" "$(get_rom_revision)"

print_fence_if_markdown
print_copy_line_if_markdown
