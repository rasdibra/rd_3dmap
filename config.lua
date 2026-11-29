Config = {
    PinInterval = 66, -- world anchor refresh; projection follows camera each frame
    ShiftMultiplier = 2.0, PostalFallbackZ = 35.0,
    Postals = { Enabled = true, Resource = "nearest-postal", File = "new-postals.json", MaxHeight = 2400, MaxVisible = 90 },
    WalkingGps = true, WalkingGpsColor = 15,
    -- Normalized native MAP tab hitboxes, matching the two supplied menu layouts.
    -- Adjust for your frontend safezone/resolution; no ESC interception.
    MapLayouts = {
        -- Latest screenshot: tab and entire satellite preview.
        {tab={0.057,0.038,0.201,0.101}, map={0.057,0.128,0.927,0.997}},
        {tab={0.095,0.027,0.224,0.083}, map={0.095,0.103,0.868,0.83}},
        {tab={0.176,0.151,0.299,0.202}, map={0.176,0.22,0.92,0.91}},
    },
    -- Mouse sensitivity is normalized to screen size; smoothing is in seconds.
    PanSensitivity = 0.85, RotationSensitivity = 360.0, TiltSensitivity = 100.0,
    ZoomSensitivity = 0.12, InputSmoothing = 0.012, KeyboardSpeed = 0.65,
    StartHeight = 850.0, MinHeight = 450.0, MaxHeight = 2400.0, FocusInterval = 1000, FocusMove = 180.0, MaxPanSpeed = 800.0,
    MapBounds = { minX = -6500.0, maxX = 6500.0, minY = -6500.0, maxY = 9000.0 },
    MaxTilt = 48.0, Fov = 55.0, Transition = 650,
    HideDynamicEntities = true, MaxBlips = 1000, MaxSprite = 957, MaxRoutePoints = 180,
    -- Only static coordinate blips, not entity tracking blips.
    BlipSprites = {1,40,50,52,60,61,72,73,76,77,80,93,108,110,120,121,124,135,136,140,141,147,150,160,198,225,226,280,304,310,357,361,365,366,402,403,404,431,446,475,478,488,489,500,524,566,618,643},
}
