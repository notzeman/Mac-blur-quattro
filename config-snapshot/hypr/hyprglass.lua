if hl.plugin.hyprglass then
    local hg = hl.plugin.hyprglass

    hg.config({
        default_theme = "dark",
        default_preset = "clear",
        tint_color = 0x8899aa22,
        brightness = 0.9,
        dark = { brightness = 0.82 },
        light = { adaptive_boost = 0.5 },
        layers = { enabled = true },
    })

    hg.layer("quickshell:bezel", {
        preset = "ui",
        mask_threshold = 0.3,
    })

    hg.preset("clear", {
        glass_opacity = 0.8,
        blur_strength = 0.7,
        dark = { brightness = 0.7 },
        light = { brightness = 1.2 },
    })
end