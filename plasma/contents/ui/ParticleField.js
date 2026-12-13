.pragma library

var turningAngle = Math.PI * (3 - Math.sqrt(5));
var shades = ["#b0afb5", "#f33542"];
var opacitySteps = 8;

function fraction(n) {
    return n - Math.floor(n);
}

function makeSeed(index, offset) {
    return fraction(Math.sin(index * 77.33 + offset * 31.85) * 93483.727);
}

function create(count) {
    const points = [];
    for (let index = 0; index < count; index++) {
        const latitude = Math.asin(1 - 2 * (index + 0.5) / count);
        const azimuth = (index * turningAngle) % (Math.PI * 2);
        const latitudeRadius = Math.cos(latitude);
        points.push({
            y: Math.sin(latitude),
            x: Math.cos(azimuth) * latitudeRadius,
            z: Math.sin(azimuth) * latitudeRadius,
            azimuth: azimuth,
            random: makeSeed(index, 1),
            wind: makeSeed(index, 2)
        });
    }
    return points;
}

function paint(context, points, buckets, layout, time, touch, motion, intensity, pulse = 0) {
    const size = layout.diameter;
    const rotation = time * 0.21 - 0.26;
    const rotatingCos = Math.cos(rotation);
    const rotatingSin = Math.sin(rotation);
    const breeze = 0.80 + 0.20 * Math.sin(time * 0.74);
    const anchor = size * (0.49 + 0.042 * pulse);
    const detail = Math.min(1, size / 450);
    const count = points.length;
    const touchRadius = size * 0.30;

    for (let i = 0; i < buckets.length; i++)
        buckets[i].length = 0;

    for (let index = 0; index < count; index++) {
        const p = points[index];
        if (p.random > intensity)
            continue;

        // The folds twist round the form, so the highlights describe a surface.
        const fold = p.azimuth * 2 + p.y * 4.4 + time * 0.68;
        const wave = Math.sin(fold);
        const radial = 0.89 + wave * (0.13 + 0.04 * pulse) + 0.035 * Math.sin(p.azimuth * 3 - p.y * 6);
        const x = (p.x * rotatingCos + p.z * rotatingSin) * radial;
        const z = (-p.x * rotatingSin + p.z * rotatingCos) * radial;
        const y = p.y * (0.98 + Math.cos(fold) * 0.09);
        const twist = -0.23 + Math.sin(p.y * 2.35 + time * 0.32) * 0.56;
        const skew = Math.sin(twist);
        const tilt = Math.cos(twist);
        const perspective = 3.8 / (3.8 - z);
        let xPixel = layout.centerX + (x * tilt - y * skew) * anchor * perspective;
        let yPixel = layout.centerY + (y * tilt + x * skew) * anchor * perspective;
        const depth = Math.max(0, Math.min(1, (z + 1) * 0.5));
        const light = 0.30 + depth * 0.42 + Math.pow(Math.max(0, wave), 3) * 0.25;
        let alpha = light * (0.34 + Math.pow(depth, 1.2) * 0.66);
        let red = (p.random < 0.24 || (wave > 0.68 - 0.19 * pulse && p.wind < 0.58)) ? 1 : 0;
        alpha += red * pulse * 0.17;

        if (motion && p.wind < 0.19 && x > -0.18) {
            const lifetime = fraction(time * 0.23 + p.random * 73.4);
            if (lifetime > 0.29) {
                const age = (lifetime - 0.29) / 0.71;
                const drift = age * (0.35 + 0.65 * age);
                xPixel += size * drift * (0.22 + p.random * 0.25) * breeze;
                yPixel -= size * drift * (0.07 + p.random * 0.12);
                yPixel += Math.sin(age * 4 + p.azimuth) * size * 0.042 * age;
                alpha *= Math.pow(1 - age, 1.4);
                red = p.random < 0.72 ? 1 : red;
            } else if (lifetime < 0.07) {
                alpha *= lifetime / 0.07;
            }
        }

        if (motion && touch.strength > 0.01) {
            const dx = xPixel - touch.x;
            const dy = yPixel - touch.y;
            const rSquared = dx * dx + dy * dy;
            if (rSquared < touchRadius * touchRadius) {
                const distance = Math.sqrt(rSquared);
                const proximity = 1 - distance / touchRadius;
                const ripple = 1 + 0.28 * Math.sin(proximity * 12 - time * 10);
                const displacement = size * 0.12 * proximity * ripple * touch.strength / (distance + 4);
                xPixel += dx * displacement;
                yPixel += dy * displacement;
                if (proximity > 0.36) {
                    red = 1;
                    alpha += Math.min(0.34, proximity * touch.strength);
                }
            }
        }

        const opacity = Math.min(opacitySteps - 1, Math.floor(alpha * opacitySteps));
        if (opacity < 1)
            continue;
        const pixel = (0.58 + depth * 1.82 + Math.max(0, wave) * 0.37) * detail;
        buckets[red * opacitySteps + opacity].push(xPixel, yPixel, pixel);
    }

    for (let level = 1; level < opacitySteps; level++) {
        context.globalAlpha = level / (opacitySteps - 1);
        for (let color = 0; color < shades.length; color++) {
            const bucket = buckets[color * opacitySteps + level];
            if (!bucket.length)
                continue;
            context.fillStyle = shades[color];
            context.beginPath();
            for (let i = 0; i < bucket.length; i += 3)
                context.rect(bucket[i], bucket[i + 1], bucket[i + 2], bucket[i + 2]);
            context.fill();
        }
    }
    context.globalAlpha = 1;
}
