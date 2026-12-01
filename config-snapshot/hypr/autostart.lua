-- Extra autostart processes.
-- o.launch_on_start("my-service")
hl.on("hyprland.start", function()
  hl.exec_cmd("hyprctl setcursor Bibata-Original-Classic 18")
end)
-- Night light on at boot: start hyprsunset at the bar widget's remembered
-- temperature, then sync the shell's nightlight state once both are up. The
-- first-party service probes the live temperature only once, so without the
-- delayed refresh it can latch "off" when it races hyprsunset's startup.
o.launch_on_start([=[bash -c 't=$(jq -r "([.bar.layout.left[],.bar.layout.center[],.bar.layout.right[]] | map(select(.id == \"io.github.marioxabel.hyprsunset\"))[0].nightTemperature) // 5500" "$HOME/.config/omarchy/shell.json" 2>/dev/null); exec hyprsunset --temperature "${t:-5500}"']=])
o.launch_on_start("bash -c 'for i in 1 2 3 4 5 6 7 8 9 10 11 12; do sleep 5; omarchy-shell nightlight refresh >/dev/null 2>&1 && break; done'")
