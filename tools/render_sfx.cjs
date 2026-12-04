const fs = require('node:fs');
const path = require('node:path');
const output = path.join(__dirname, '..', 'audio');
const rate = 24000;
const tau = Math.PI * 2;
const sounds = Object.create(null);

function random(seed) {
  return () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 0x100000000 * 2 - 1;
  };
}

function noise(seed, frequencies) {
  const next = random(seed);
  const state = frequencies.map(() => 0);
  const coefficients = frequencies.map(frequency => 1 - Math.exp(-tau * frequency / rate));
  return () => {
    const raw = next();
    for (let band = 0; band < state.length; band++) {
      state[band] += (raw - state[band]) * coefficients[band];
    }
    return state;
  };
}

const pulse = (time, attack, decay) => time < 0 ? 0 : (1 - Math.exp(-time / attack)) * Math.exp(-time / decay);
const wave = (time, frequency) => Math.sin(tau * time * frequency);

function render(name, seconds, channels, recipe, loop = false) {
  const count = Math.round(seconds * rate);
  const frames = Array.from({length: channels}, (_, channel) => {
    const sample = recipe(channel);
    return Float32Array.from({length: count}, (_, index) => {
      const time = index / rate;
      return sample(time) * (loop ? 1 : Math.min(1, (seconds - time) / 0.035));
    });
  });
  if (loop) {
    const seam = Math.round(rate * 0.46);
    for (const channel of frames) {
      for (let index = 0; index < seam; index++) {
        const blend = index / seam;
        const tail = channel[count - seam + index];
        channel[index] = tail * (1 - blend) + channel[index] * blend;
      }
    }
    for (let channel = 0; channel < channels; channel++) frames[channel] = frames[channel].subarray(0, count - seam);
  }
  sounds[name] = frames;
}

const impacts = {
  ground: (t, low, middle, high, variant) => (
    (low * 0.88 + wave(t, 103 + variant * 11) * 0.115) * pulse(t, 0.002, 0.041)
    + (high - middle) * (0.32 * pulse(t, 0.001, 0.055) + 0.18 * pulse(t - 0.031, 0.002, 0.046))
  ),
  wood: (t, low, middle, high, variant) => (
    (low * 0.51 + wave(t, 131 + variant * 18) * 0.12 + wave(t, 272) * 0.045) * pulse(t, 0.002, 0.049)
      + (high - middle) * 0.23 * pulse(t, 0.001, 0.055)
  ),
  metal: (t, low, middle, high, variant) => (
    (middle * 0.31 + wave(t, 178 + variant * 29) * 0.079 + wave(t, 386) * 0.048 + wave(t, 713) * 0.034)
      * pulse(t, 0.001, 0.083) + (high - middle) * 0.24 * pulse(t, 0.001, 0.043)
  ),
};

for (const [surface, impact] of Object.entries(impacts)) {
  for (let variant = 0; variant < 3; variant++) {
    render(`step-${surface}-${variant + 1}`, 0.24, 1, () => {
      const source = noise(410 + variant * 87, [120, 970, 6650]);
      return t => impact(t, ...source(), variant);
    });
  }
}

render('jump-brush', 0.29, 1, () => {
  const source = noise(898, [210, 1150, 6500]);
  return t => {
    const [low, middle, high] = source();
    return (middle - low) * 0.35 * pulse(t, 0.008, 0.07) + (high - middle) * 0.13 * pulse(t - 0.020, 0.008, 0.074);
  };
});

render('splash', 0.65, 1, () => {
  const source = noise(639, [100, 1450, 7200]);
  return t => {
    const [low, middle, high] = source();
    return (middle - low) * (0.7 * pulse(t, 0.008, 0.087) + 0.4 * pulse(t - 0.083, 0.005, 0.12))
      + (high - middle) * 0.17 * pulse(t - 0.032, 0.005, 0.18);
  };
});

render('leaves', 0.88, 1, () => {
  const source = noise(1181, [170, 1050, 6500]);
  return t => {
    const [low, middle, high] = source();
    const movement = 0.46 * pulse(t, 0.051, 0.25) + 0.31 * pulse(t - 0.23, 0.017, 0.15);
    return ((high - middle) * 0.47 + (middle - low) * 0.29) * movement;
  };
});

render('cage', 0.41, 1, () => {
  const source = noise(1517, [180, 1300, 6800]);
  return t => {
    const [low, middle, high] = source();
    const clack = 0.69 * pulse(t, 0.001, 0.043) + 0.46 * pulse(t - 0.09, 0.003, 0.08);
    return (middle * 0.43 + (high - middle) * 0.27 + wave(t, 388) * 0.06 + low * 0.25) * clack;
  };
});

render('roar-air', 0.47, 1, () => {
  const source = noise(435, [190, 700, 4700]);
  return t => {
    const [low, middle, high] = source();
    return (low * 0.8 + (middle - low) * 0.34 + (high - middle) * 0.065)
      * pulse(t, 0.019, 0.14) * (0.78 + wave(t, 41) * 0.22);
  };
});

render('bite-snap', 0.14, 1, () => {
  const source = noise(904, [230, 1600, 6900]);
  return t => {
    const [low, middle, high] = source();
    return (middle * 0.48 + (high - middle) * 0.42 + low * 0.32) * pulse(t, 0.001, 0.032);
  };
});

render('rat-scrape', 0.42, 1, () => {
  const source = noise(1605, [210, 1150, 6800]);
  return t => {
    const [low, middle, high] = source();
    const scratches = pulse(t, 0.003, 0.056) + pulse(t - 0.103, 0.004, 0.069);
    return ((high - middle) * 0.62 + (middle - low) * 0.33) * scratches;
  };
});

render('hurt-brush', 0.24, 1, () => {
  const source = noise(117, [180, 1180, 5100]);
  return t => {
    const [low, middle, high] = source();
    return (low * 0.67 + (middle - low) * 0.28 + (high - middle) * 0.12) * pulse(t, 0.005, 0.084);
  };
});

const ambiences = {
  forest: (t, low, middle, high) =>
    low * (0.23 + 0.14 * wave(t, 0.21)) + (middle - low) * 0.12 + (high - middle) * (0.035 + 0.017 * wave(t, 0.46)),
  basin: (t, low, middle, high) =>
    low * 0.22 + (middle - low) * (0.15 + 0.07 * wave(t, 0.83) + 0.06 * wave(t, 1.26)) + (high - middle) * 0.048,
  station: (t, low, middle, high) =>
    (low * 0.38 + (middle - low) * 0.16 + (high - middle) * 0.055) * (0.70 + 0.23 * wave(t, 0.27) + 0.06 * wave(t, 0.64)),
  factory: (t, low, middle, high) =>
    (low * 0.6 + (middle - low) * 0.085 + (high - middle) * 0.032) * (0.88 + 0.12 * wave(t, 6.7))
      + wave(t, 43.1) * 0.024 + wave(t, 86.2) * 0.008,
  quiet: (t, low, middle, high) =>
    low * 0.12 + (middle - low) * (0.065 + 0.025 * wave(t, 0.18)) + (high - middle) * 0.02,
};

let zone = 0;
for (const [name, ambience] of Object.entries(ambiences)) {
  const seed = 1200 + zone++ * 211;
  render(`room-${name}`, 8.5, 2, channel => {
    const common = noise(seed, [160, 990, 5100]);
    const side = noise(seed + 500 + channel * 91, [160, 990, 5100]);
    return t => ambience(t, ...common()) * 0.75 + ambience(t + channel * 0.17, ...side()) * 0.25;
  }, true);
}

function wav(filename, frames) {
  const channels = frames.length;
  const count = frames[0].length;
  const size = count * channels * 2;
  const bytes = Buffer.alloc(44 + size);
  bytes.write('RIFF', 0);
  bytes.writeUInt32LE(36 + size, 4);
  bytes.write('WAVEfmt ', 8);
  bytes.writeUInt32LE(16, 16);
  bytes.writeUInt16LE(1, 20);
  bytes.writeUInt16LE(channels, 22);
  bytes.writeUInt32LE(rate, 24);
  bytes.writeUInt32LE(rate * channels * 2, 28);
  bytes.writeUInt16LE(channels * 2, 32);
  bytes.writeUInt16LE(16, 34);
  bytes.write('data', 36);
  bytes.writeUInt32LE(size, 40);
  for (let index = 0; index < count; index++) {
    for (let channel = 0; channel < channels; channel++) {
      const sample = Math.max(-1, Math.min(1, frames[channel][index]));
      bytes.writeInt16LE(Math.round(sample * 32767), 44 + (index * channels + channel) * 2);
    }
  }
  fs.writeFileSync(filename, bytes);
}

fs.mkdirSync(output, {recursive: true});
for (const [name, frames] of Object.entries(sounds)) wav(path.join(output, `${name}.wav`), frames);
