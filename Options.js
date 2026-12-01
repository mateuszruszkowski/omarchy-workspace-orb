const fields = {
    baseSize:     { initial: 42,   min: 28,  max: 80 },
    reachPercent: { initial: 100,  min: 0,   max: 250 },
    zoomPercent:  { initial: 150,  min: 100, max: 200 },
    idleOpacity:  { initial: 74,   min: 20,  max: 100 },
    dwellMs:      { initial: 2000, min: 500, max: 5000 },
    dwellEnabled: { initial: true }
}

function normalize(key, value) {
    if (!Object.prototype.hasOwnProperty.call(fields, key)) return undefined
    const field = fields[key]
    if (typeof field.initial === "boolean") return typeof value === "boolean" ? value : field.initial
    return Number.isFinite(value) ? Math.min(field.max, Math.max(field.min, Math.round(value))) : field.initial
}
