import { writeFileSync } from "node:fs";
import { deflateSync } from "node:zlib";

const ink = "#101023";
const black = "#191830";

class Pixels {
  constructor(width, height) {
    this.width = width;
    this.height = height;
    this.data = Buffer.alloc(width * height * 4);
  }

  dot(x, y, color) {
    x = Math.round(x);
    y = Math.round(y);
    if (x < 0 || x >= this.width || y < 0 || y >= this.height) return;
    const hex = color.slice(1);
    const i = (y * this.width + x) * 4;
    this.data[i] = Number.parseInt(hex.slice(0, 2), 16);
    this.data[i + 1] = Number.parseInt(hex.slice(2, 4), 16);
    this.data[i + 2] = Number.parseInt(hex.slice(4, 6), 16);
    this.data[i + 3] = hex.length === 8 ? Number.parseInt(hex.slice(6, 8), 16) : 255;
  }

  box(x, y, width, height, color) {
    for (let row = 0; row < height; row++) {
      for (let col = 0; col < width; col++) this.dot(x + col, y + row, color);
    }
  }

  line(a, b, color, width = 1) {
    const steps = Math.ceil(Math.max(Math.abs(b[0] - a[0]), Math.abs(b[1] - a[1])));
    const offset = -Math.floor((width - 1) / 2);
    for (let i = 0; i <= steps; i++) {
      const t = steps === 0 ? 0 : i / steps;
      this.box(a[0] + (b[0] - a[0]) * t + offset, a[1] + (b[1] - a[1]) * t + offset, width, width, color);
    }
  }

  poly(points, color, outline) {
    const top = Math.ceil(Math.min(...points.map(p => p[1])));
    const bottom = Math.floor(Math.max(...points.map(p => p[1])));
    for (let y = top; y <= bottom; y++) {
      const edges = [];
      for (let i = 0; i < points.length; i++) {
        const a = points[i];
        const b = points[(i + 1) % points.length];
        if ((a[1] <= y && b[1] > y) || (b[1] <= y && a[1] > y)) {
          edges.push(a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]));
        }
      }
      edges.sort((a, b) => a - b);
      for (let i = 0; i < edges.length - 1; i += 2) {
        const start = Math.ceil(edges[i]);
        const end = Math.floor(edges[i + 1]);
        for (let x = start; x <= end; x++) this.dot(x, y, color);
      }
    }
    if (outline) {
      for (let i = 0; i < points.length; i++) {
        this.line(points[i], points[(i + 1) % points.length], outline);
      }
    }
  }

  place(cell, x, y) {
    for (let row = 0; row < cell.height; row++) {
      const start = row * cell.width * 4;
      const target = ((row + y) * this.width + x) * 4;
      cell.data.copy(this.data, target, start, start + cell.width * 4);
    }
  }

  save(name) {
    const chunk = (type, bytes) => {
      const header = Buffer.from(type);
      const size = Buffer.alloc(4);
      size.writeUInt32BE(bytes.length);
      const checksum = Buffer.alloc(4);
      let crc = -1;
      for (const byte of Buffer.concat([header, bytes])) {
        crc ^= byte;
        for (let i = 0; i < 8; i++) crc = crc >>> 1 ^ (crc & 1 ? 0xedb88320 : 0);
      }
      checksum.writeUInt32BE((~crc) >>> 0);
      return Buffer.concat([size, header, bytes, checksum]);
    };
    const header = Buffer.alloc(13);
    header.writeUInt32BE(this.width, 0);
    header.writeUInt32BE(this.height, 4);
    header[8] = 8;
    header[9] = 6;
    const scanline = this.width * 4 + 1;
    const scanlines = Buffer.alloc(this.height * scanline);
    for (let y = 0; y < this.height; y++) {
      this.data.copy(scanlines, y * scanline + 1, y * this.width * 4, (y + 1) * this.width * 4);
    }
    writeFileSync(new URL(name + ".png", import.meta.url), Buffer.concat([
      Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
      chunk("IHDR", header),
      chunk("IDAT", deflateSync(scanlines, { level: 9 })),
      chunk("IEND", Buffer.alloc(0)),
    ]));
  }
}

const palettes = {
  player: {
    cloth: "#cfccae", light: "#fff1c8", shade: "#899892", hem: "#467876",
    pants: "#31566a", fold: "#5a8f97", trim: "#ea7455", signal: "#ffb379",
    mask: "#2c3651", skin: "#e2a376",
  },
  melee: {
    cloth: "#5e526e", light: "#8b7893", shade: "#372c48", hem: "#784750",
    pants: "#32273f", fold: "#544560", trim: "#cf4c55", signal: "#ff9c7c",
    mask: "#302739", skin: "#675277",
  },
  ranged: {
    cloth: "#626189", light: "#9996c1", shade: "#3f3a60", hem: "#7865a3",
    pants: "#363659", fold: "#626795", trim: "#a66ddd", signal: "#e4acf4",
    mask: "#332a53", skin: "#887caf",
  },
  bomber: {
    cloth: "#82684c", light: "#b39457", shade: "#554147", hem: "#764c42",
    pants: "#46364a", fold: "#72594b", trim: "#ed9146", signal: "#ffd878",
    mask: "#3e2c3c", skin: "#a7825e",
  },
};

const runningFeet = [
  [[23, 45], [17, 55], [38, 46], [46, 54]],
  [[23, 45], [21, 55], [37, 44], [42, 49]],
  [[27, 47], [26, 55], [36, 43], [28, 46]],
  [[36, 45], [42, 52], [35, 46], [27, 55]],
  [[39, 47], [48, 55], [24, 46], [20, 54]],
  [[39, 47], [43, 55], [23, 46], [21, 51]],
  [[35, 47], [36, 55], [26, 42], [30, 46]],
  [[28, 45], [24, 53], [32, 49], [39, 55]],
];

function bodyPose(role, clip, frame) {
  const p = {
    hip: [31, 37], chest: [32, 26], head: [34, 16], rear: [23, 55], rearKnee: [25, 47],
    foot: [39, 55], knee: [38, 47], arm: [38, 28], elbow: [42, 36], hand: [40, 40],
    blade: [24, 50], scarf: [16, 26], hatTilt: 0, defeated: false, charge: false,
  };
  const moving = clip === "run" || clip === "walk";
  const airborne = clip === "jump" || clip === "fall";
  if (clip === "idle" || moving) {
    const bob = (moving ? [2, 1, 0, 1, 2, 1, 0, 1] : [0, 0, 1, 1, 0, 0])[frame];
    p.hip[1] += bob;
    p.chest[1] += bob;
    p.head[1] += bob;
    p.elbow[1] += bob;
    p.scarf[1] += moving ? [0, -2, -4, -3, -1, 1, 0, -1][frame] : [0, 1, 2, 2, 1, -1][frame];
  }
  if (moving) {
    [p.rearKnee, p.rear, p.knee, p.foot] = runningFeet[frame];
    p.chest[0] += 4;
    p.head[0] += 4;
    p.arm[0] += 3;
    p.hand = [40 + [0, 2, 3, 1, -1, -2, -2, -1][frame], 34 + frame % 2];
    p.elbow = [35 + frame % 3, 32];
    p.blade = [16 + frame % 3, 25 - frame % 4];
    p.scarf = [8 + frame % 3, p.scarf[1] - 2];
    p.hatTilt = 2;
  }
  if (airborne) {
    p.hip = [30, 35];
    p.head = [35, 14 + frame];
    p.chest = [33, 24 + frame];
    p.rearKnee = [24, 38 + frame];
    p.rear = [14 + frame, 43 + frame];
    p.knee = [43, 37 + frame * 2];
    p.foot = clip === "jump" ? [34, 46 + frame] : [42, 53 - frame];
    p.hand = [42, 27 + frame];
    p.elbow = [36, 31];
    p.blade = [17, 17 + frame * 2];
    p.scarf = [11, 15 + frame * 3];
  }
  if (clip.startsWith("light_") || clip === "heavy" || clip === "attack") {
    const type = Number(clip.at(-1));
    const swings = [
      [[31, 29], [14, 31], [27, 24], [13, 16], [48, 23], [62, 24], [47, 34], [61, 45], [45, 43], [53, 59], [39, 43], [23, 55], [36, 37], [20, 47], [38, 38], [24, 50]],
      [[28, 44], [12, 43], [31, 45], [16, 56], [47, 42], [61, 53], [50, 30], [63, 18], [46, 23], [57, 7], [41, 23], [22, 14], [37, 32], [21, 29], [40, 39], [24, 50]],
      [[28, 29], [13, 23], [30, 28], [10, 35], [53, 26], [63, 18], [56, 32], [63, 36], [54, 37], [63, 49], [45, 43], [60, 52], [41, 45], [31, 58], [40, 40], [24, 50]],
    ];
    let entry = 0;
    let curve = swings[0];
    if (clip.startsWith("light_")) {
      entry = frame * 2;
      curve = swings[type];
    } else if (clip === "heavy") {
      entry = [4, 4, 6, 8, 10, 12, 14][frame];
      curve = swings[2];
    } else {
      entry = [4, 4, 6, 8, 10, 14][frame];
    }
    p.hand = curve[entry];
    p.blade = curve[entry + 1];
    p.elbow = [Math.round((p.hand[0] + 38) / 2), Math.round((p.hand[1] + 30) / 2) + 3];
    const anticipation = clip.startsWith("light_") && frame < 2;
    const strike = clip.startsWith("light_") ? frame >= 2 && frame < 6 : frame < 4;
    if (anticipation) {
      p.hip = [26, 38];
      p.head = [31, 18];
      p.chest = [27, 28];
    } else if (strike) {
      p.hip = [34, 37];
      p.head = [41, 19];
      p.chest = [39, 28];
      p.arm = [42, 29];
      p.foot = [47, 55];
      p.knee = [42, 45];
      p.rear = [16, 55];
      p.rearKnee = [26, 45];
      p.scarf = [10, 19 + 2 * frame];
      p.hatTilt = 2;
    }
  }
  if (clip === "heavy_windup" || clip === "attack_windup" || clip === "fuse") {
    p.hip = [29 - Math.floor(frame / 2), 38 + (frame % 2)];
    p.head = [32 - Math.floor(frame / 2), 16 + Math.floor(frame / 2)];
    p.chest = [30 - Math.floor(frame / 2), 26 + Math.floor(frame / 2)];
    p.hand = [29 - frame, 34 - frame * 2];
    p.blade = [11 + frame, 29 - frame * 4];
    p.arm = [35, 29];
    p.elbow = [35, 33 - frame];
    p.scarf = [13 + frame % 2, 22 + frame % 3];
    p.charge = frame % 2 === 0;
  }
  if (clip === "death") {
    const slump = [0, 4, 9, 15, 20, 24, 26][frame];
    p.hip = [31 - frame, Math.min(50, 37 + slump)];
    p.chest = [31 - frame * 2, 26 + slump];
    p.head = [32 - frame * 3, 16 + slump + frame * 2];
    p.hand = [44 - frame, 36 + Math.round(slump * 0.65)];
    p.elbow = [42 - frame * 2, 34 + Math.round(slump * 0.75)];
    p.arm = [39 - frame * 2, 30 + Math.round(slump * 0.8)];
    p.blade = [60 - frame, 23 + frame * 5];
    p.foot = [41 + frame, 55];
    p.knee = [37 + frame, 46 + Math.floor(frame / 2)];
    p.rear = [20 + frame, 55];
    p.rearKnee = [22 + frame, 49 + Math.floor(frame / 2)];
    p.scarf = [11, 25 + slump];
    p.hatTilt = -frame;
    p.defeated = true;
  }
  if (role === "ranged" && !p.defeated) {
    const recoil = clip === "attack" ? [3, 5, 3, 2, 1, 0][frame] : 0;
    p.hand = [p.chest[0] + 11 - recoil, p.chest[1] + 4];
    p.elbow = [p.chest[0] + 3, p.chest[1] + 10];
    p.charge = p.charge || clip === "attack" && frame < 3;
  }
  return p;
}

function paintBlade(d, from, to, role, glow) {
  const dx = to[0] - from[0];
  const dy = to[1] - from[1];
  const length = Math.max(1, Math.hypot(dx, dy));
  const tangent = [dx / length, dy / length];
  const normal = [-tangent[1], tangent[0]];
  const at = (feet, side = 0) => [
    from[0] + tangent[0] * feet + normal[0] * side,
    from[1] + tangent[1] * feet + normal[1] * side,
  ];
  const steel = role === "player" ? "#bfd9d4" : "#be637b";
  const edge = role === "player" ? "#f9f5cf" : "#ffb084";
  d.poly([at(4, -2), at(length - 3, -2), to, at(length - 5, 2), at(4, 2)], steel, ink);
  d.line(at(5, -1), at(length - 3, -1), edge);
  d.line(at(-3), at(4), "#594157", 3);
  d.line(at(4, -3), at(4, 3), "#f2b36b", 2);
  if (glow) {
    d.dot(...at(length - 1, -3), "#fff5c6");
    d.dot(...at(length + 1, 1), "#e39354");
  }
}

function paintLeg(d, hip, knee, foot, p, front) {
  const shift = front ? 1 : -1;
  d.line([hip[0] + shift, hip[1]], knee, ink, 9);
  d.line(knee, [foot[0], foot[1] - 2], ink, 7);
  d.line(hip, knee, front ? p.pants : p.shade, 7);
  d.line(knee, [foot[0], foot[1] - 2], front ? p.pants : p.shade, 5);
  d.line([hip[0] + 2, hip[1] + 2], [knee[0] + 2, knee[1]], front ? p.fold : p.pants);
  d.line([knee[0] + 1, knee[1] + 2], [foot[0] + 1, foot[1] - 3], p.fold);
  d.poly([[foot[0] - 4, foot[1] - 4], [foot[0] + 3, foot[1] - 4], [foot[0] + 6, foot[1] - 1], [foot[0] + 6, foot[1]], [foot[0] - 4, foot[1]]], front ? p.mask : black, ink);
  d.line([foot[0], foot[1] - 1], [foot[0] + 4, foot[1] - 1], front ? p.light : p.shade);
}

function actorFrame(role, clip, frame, p = palettes[role]) {
  const d = new Pixels(64, 64);
  const pose = bodyPose(role, clip, frame);
  const [hx, hy] = pose.head;
  const [cx, cy] = pose.chest;
  const [bx, by] = pose.hip;
  const [sx, sy] = pose.scarf;
  d.poly([[hx - 4, hy + 7], [hx - 8, hy + 9], [sx + 8, sy + 2], [sx, sy + 4], [sx + 4, sy], [sx - 1, sy - 3], [sx + 10, sy - 2], [hx - 6, hy + 6]], p.trim, ink);
  d.line([sx + 4, sy], [sx + 10, sy], p.signal);

  if (role === "bomber") {
    d.poly([[cx - 14, cy - 4], [cx - 6, cy - 6], [cx - 4, cy + 10], [cx - 9, cy + 15], [cx - 17, cy + 11], [cx - 18, cy]], "#3d3040", ink);
    d.box(cx - 17, cy, 4, 10, "#89744e");
    d.box(cx - 12, cy - 3, 3, 13, "#bf7044");
    d.line([cx - 13, cy + 1], [cx - 9, cy + 1], pose.charge ? "#fff5ad" : "#eb753a", 2);
    d.dot(cx - 16, cy + 3, pose.charge ? "#fff5ad" : "#d2a85f");
    d.dot(cx - 16, cy + 7, pose.charge ? "#fff5ad" : "#d2a85f");
  }

  paintLeg(d, [bx - 3, by], pose.rearKnee, pose.rear, p, false);
  paintLeg(d, [bx + 3, by], pose.knee, pose.foot, p, true);
  d.poly([[cx - 8, cy - 3], [cx + 7, cy - 3], [cx + 10, cy + 1], [bx + 8, by + 5], [bx - 7, by + 7], [bx - 12, by + 3]], p.cloth, ink);
  d.poly([[cx - 7, cy], [cx - 3, cy + 2], [bx - 3, by + 1], [bx - 8, by + 4], [bx - 10, by]], p.shade);
  d.poly([[cx + 1, cy - 2], [cx + 6, cy - 2], [cx + 5, cy + 4], [bx + 1, by]], p.light);
  d.line([cx - 2, cy + 1], [bx + 3, by + 3], role === "player" ? "#596f75" : p.light, 2);
  d.line([bx - 8, by + 1], [bx + 8, by + 1], p.hem, 3);
  d.line([bx - 6, by + 1], [bx + 6, by + 1], p.trim);
  d.dot(bx + 6, by, p.signal);
  d.dot(bx + 2, by - 4, p.light);
  d.dot(bx + 3, by - 6, p.light);

  if (role === "player") {
    d.poly([[hx - 7, hy - 3], [hx + 5, hy - 4], [hx + 9, hy + 1], [hx + 6, hy + 6], [hx - 2, hy + 8], [hx - 7, hy + 5]], p.skin, ink);
    d.poly([[hx - 6, hy + 2], [hx + 8, hy + 3], [hx + 4, hy + 7], [hx - 2, hy + 7]], p.mask);
    d.line([hx + 2, hy + 1], [hx + 6, hy + 1], "#fff2c6");
    const tilt = pose.hatTilt;
    d.poly([[hx - 15, hy - 1 - tilt], [hx - 6, hy - 7], [hx - 2, hy - 12], [hx + 3, hy - 12], [hx + 7, hy - 9], [hx + 12, hy - 4 + Math.floor(tilt / 2)], [hx + 14, hy - 1 + Math.floor(tilt / 2)], [hx + 5, hy + 1], [hx - 7, hy + 1]], "#a46d4e", ink);
    d.poly([[hx - 12, hy - 2 - tilt], [hx - 4, hy - 7], [hx, hy - 11], [hx + 4, hy - 10], [hx + 9, hy - 5], [hx + 12, hy - 2]], "#e1b47b");
    d.line([hx - 9, hy - 3], [hx + 8, hy - 3], "#fff0ae");
    d.line([hx - 5, hy - 6], [hx + 6, hy - 6], "#c38e58");
    d.line([hx - 4, hy - 1], [hx + 9, hy - 1], "#563c48");
  } else {
    d.poly([[hx - 9, hy - 4], [hx - 5, hy - 9], [hx + 4, hy - 9], [hx + 9, hy - 6], [hx + 11, hy - 1], [hx + 9, hy + 4], [hx + 5, hy + 8], [hx - 3, hy + 8], [hx - 8, hy + 3]], p.mask, ink);
    d.poly([[hx - 8, hy - 4], [hx - 4, hy - 8], [hx + 4, hy - 8], [hx + 8, hy - 5], [hx + 5, hy - 2], [hx - 5, hy - 1]], p.cloth);
    d.line([hx - 4, hy - 7], [hx + 4, hy - 7], p.light);
    d.line([hx - 1, hy], [hx + 9, hy - 1], p.trim, 2);
    d.line([hx + 3, hy - 1], [hx + 8, hy - 1], p.signal);
    d.line([hx + 1, hy + 3], [hx + 6, hy + 4], p.shade, 2);
    d.box(hx - 6, hy + 1, 2, 3, p.light);
    if (role === "ranged") {
      d.line([hx - 6, hy - 5], [hx - 11, hy - 12], p.shade, 2);
      d.dot(hx - 11, hy - 12, p.signal);
    }
  }

  if (role === "player" || role === "melee") {
    if (role === "player") {
      d.line([bx - 8, by + 2], [bx - 16, by + 10], ink, 4);
      d.line([bx - 9, by + 1], [bx - 16, by + 9], "#76565a", 2);
      d.dot(bx - 16, by + 9, "#e9ad72");
    }
    paintBlade(d, pose.hand, pose.blade, role, pose.charge);
  }

  d.line(pose.arm, pose.elbow, ink, 8);
  d.line(pose.arm, pose.elbow, p.cloth, 6);
  d.line([pose.arm[0] + 1, pose.arm[1] - 1], [pose.elbow[0] + 1, pose.elbow[1] - 1], p.light, 2);
  d.line(pose.elbow, pose.hand, ink, 5);
  d.line(pose.elbow, pose.hand, p.shade, 3);
  d.box(pose.hand[0] - 1, pose.hand[1] - 1, 3, 3, p.skin);
  d.dot(pose.hand[0] + 1, pose.hand[1] - 1, p.light);

  if (role === "ranged") {
    const shotX = pose.hand[0];
    const shotY = pose.hand[1];
    d.poly([[shotX - 9, shotY - 3], [shotX + 13, shotY - 3], [shotX + 15, shotY], [shotX + 7, shotY + 2], [shotX - 3, shotY + 1], [shotX - 5, shotY + 5], [shotX - 8, shotY + 5]], "#514466", ink);
    d.line([shotX - 6, shotY - 2], [shotX + 13, shotY - 2], p.light);
    d.box(shotX + 7, shotY - 1, 7, 1, p.signal);
    d.box(shotX - 2, shotY + 2, 3, 2, p.trim);
    if (pose.charge) {
      d.poly([[shotX + 15, shotY - 1], [shotX + 19, shotY - 4], [shotX + 18, shotY - 1], [shotX + 23, shotY], [shotX + 17, shotY + 3]], "#e4acf4");
      d.dot(shotX + 17, shotY, "#fff1c8");
    }
  }
  return d;
}

const crimsonSamurai = {
  ...palettes.player,
  cloth: "#bd4755", light: "#fa9a72", shade: "#71334f", hem: "#cb744c",
  pants: "#50364e", fold: "#96687a", trim: "#f8bd6d", signal: "#ffe8a3", mask: "#412b49",
};

const indigoOnmyoji = {
  cloth: "#6a5a99", light: "#a69bca", shade: "#40345e", hem: "#7770ad",
  pants: "#3c3d66", fold: "#65618c", trim: "#e09690", signal: "#edb6f9",
  mask: "#252443", skin: "#dbab9e", paper: "#ffe8c1", spirit: "#c679ed", mist: "#8e7dd061",
};

const moonOnmyoji = {
  ...indigoOnmyoji,
  cloth: "#8bb6c6", light: "#d5eef0", shade: "#376680", hem: "#62939e",
  pants: "#365477", fold: "#6799a9", trim: "#dfbd73", signal: "#d1f6ed",
  mask: "#284457", paper: "#fff9d9", spirit: "#92ddcf", mist: "#7cb8c270",
};

function paintTalisman(d, x, y, tilt, p) {
  d.poly([[x - 2, y - 4], [x + 2, y - 4], [x + 2 + tilt, y + 5], [x - 2 + tilt, y + 5]], p.paper, ink);
  d.line([x, y - 3], [x + tilt, y + 2], p.trim);
  d.dot(x + tilt + 1, y + 1, p.spirit);
}

function onmyojiFrame(clip, frame, p) {
  const d = new Pixels(64, 64);
  const casting = clip === "light_0";
  const floating = clip === "levitate";
  const pose = bodyPose("player", casting || floating ? "idle" : clip, frame % (casting || floating ? 6 : 8));
  let rearWrist = [pose.chest[0] - 8, pose.chest[1] + 12];
  if (casting) {
    const gestures = [[36, 32], [38, 26], [41, 24], [48, 24], [49, 20], [46, 25], [43, 29], [40, 35]];
    pose.hand = gestures[frame];
    pose.elbow = [Math.round((pose.chest[0] + pose.hand[0]) / 2), pose.hand[1] + 5];
    rearWrist = [24, 29 + frame % 4];
  } else if (floating) {
    const bob = [0, -1, -2, -3, -2, -1, 0, 1][frame];
    for (const key of ["head", "hip", "chest", "arm"]) pose[key][1] += bob;
    pose.rearKnee = [26, 42 + bob];
    pose.rear = [22, 49 + bob];
    pose.knee = [39, 43 + bob];
    pose.foot = [40, 51 + bob];
    pose.elbow = [40, 30 + bob];
    pose.hand = [48, 27 + bob];
    rearWrist = [14, 27 + bob];
  }

  const [hx, hy] = pose.head;
  const [cx, cy] = pose.chest;
  const [bx, by] = pose.hip;
  const [sx, sy] = pose.scarf;
  const hem = pose.defeated ? Math.min(55, by + 8) : Math.min(51, Math.max(pose.rear[1], pose.foot[1]) - 5);
  const foldX = pose.defeated ? 43 : Math.min(pose.rear[0], bx - 8);
  const foldY = pose.defeated ? 55 : hem;

  d.poly([[cx - 6, cy - 1], [sx + 4, sy - 1], [sx - 2, sy + 4], [sx + 7, sy + 3], [cx - 7, cy + 5]], p.trim, ink);
  d.line([sx + 4, sy + 2], [cx - 7, cy + 1], p.paper);
  paintLeg(d, [bx - 3, by], pose.rearKnee, pose.rear, p, false);
  paintLeg(d, [bx + 3, by], pose.knee, pose.foot, p, true);
  d.poly([[bx - 8, by - 4], [bx + 8, by - 4], [bx + 16, hem], [bx + 6, hem + 2], [bx + 1, hem - 2], [foldX, foldY], [foldX - 3, foldY - 3]], p.cloth, ink);
  d.line([bx - 3, by + 1], [foldX + 3, foldY - 2], p.shade, 2);
  d.line([bx + 4, by], [bx + 12, hem - 2], p.light);
  d.line([foldX - 1, foldY - 2], [bx - 2, hem - 2], p.trim);
  d.line([bx + 7, hem], [bx + 13, hem - 1], p.trim);

  const [rx, ry] = rearWrist;
  d.poly([[cx - 6, cy - 2], [cx - 2, cy + 1], [rx + 2, ry + 4], [rx - 1, ry + 8], [rx - 9, ry + 5], [rx - 6, ry - 2]], p.shade, ink);
  d.line([rx - 7, ry + 4], [rx - 1, ry + 5], p.hem);
  d.poly([[cx - 7, cy - 4], [cx + 7, cy - 4], [cx + 9, cy + 1], [bx + 7, by + 4], [bx - 6, by + 6], [bx - 10, by + 1]], p.cloth, ink);
  d.poly([[cx - 5, cy - 2], [cx, cy + 3], [bx - 3, by + 2], [bx - 8, by]], p.shade);
  d.line([cx + 4, cy - 2], [bx - 2, by + 1], p.light, 3);
  d.line([cx - 3, cy - 2], [bx + 5, by + 2], p.paper, 2);
  d.line([bx - 6, by + 2], [bx + 7, by + 2], p.hem, 3);
  d.box(bx - 2, by, 4, 5, p.trim);
  d.dot(bx, by + 1, p.paper);

  const [ax, ay] = pose.arm;
  const [ex, ey] = pose.elbow;
  const [wx, wy] = pose.hand;
  d.poly([[ax - 3, ay - 4], [ax + 4, ay - 4], [ex + 5, ey - 4], [wx + 1, wy - 3], [wx + 2, wy + 5], [ex + 3, ey + 9], [ex - 4, ey + 7], [ax - 4, ay + 2]], p.cloth, ink);
  d.line([ax + 1, ay - 2], [ex + 3, ey - 2], p.light, 2);
  d.line([wx, wy + 2], [ex + 2, ey + 6], p.trim);
  d.box(wx - 1, wy - 1, 4, 3, p.skin);
  d.dot(wx + 2, wy - 1, p.paper);

  d.poly([[hx - 6, hy - 5], [hx + 5, hy - 5], [hx + 7, hy], [hx + 6, hy + 6], [hx, hy + 8], [hx - 4, hy + 5]], p.skin, ink);
  d.poly([[hx - 7, hy - 7], [hx - 1, hy - 8], [hx + 5, hy - 6], [hx + 6, hy - 3], [hx, hy - 2], [hx - 3, hy + 4], [hx - 7, hy + 3]], p.mask, ink);
  d.line([hx + 2, hy], [hx + 5, hy], p.mask);
  const lean = pose.defeated ? Math.floor(frame / 2) : clip === "run" ? 3 : 0;
  d.poly([[hx - 9, hy - 4], [hx - 7 - lean, hy - 12], [hx - 4 - lean, Math.max(2, hy - 16)], [hx - lean, Math.max(3, hy - 13)], [hx + 5, hy - 8], [hx + 8, hy - 5]], p.mask, ink);
  d.line([hx - 6 - lean, hy - 11], [hx - 6, hy - 6], p.hem);
  d.line([hx - 7, hy - 5], [hx + 6, hy - 6], p.light);
  d.dot(hx + 1, hy - 7, p.paper);
  d.line([hx - 6, hy - 4], [hx - 7, hy + 7], p.trim);

  if (!pose.defeated) {
    paintTalisman(d, wx + (casting ? 5 : 3), wy + (casting ? -4 : 3), casting ? frame % 3 - 1 : 1, p);
    if (casting && frame >= 2 && frame <= 6 || floating) {
      const phase = frame * Math.PI / 4;
      const center = floating ? [32, 51] : [wx + 7, wy - 3];
      for (let mote = 0; mote < 4; mote++) {
        const angle = phase + mote * Math.PI / 2;
        const x = Math.round(center[0] + Math.cos(angle) * (floating ? 19 : 7 + frame));
        const y = Math.round(center[1] + Math.sin(angle) * (floating ? 5 : 9));
        d.dot(x, y, p.spirit);
        d.dot(x + 1, y, p.paper);
        if (mote % 2 === 0) d.line([x - 4, y + 1], [x - 1, y + 1], p.mist);
      }
    }
  }
  return d;
}

function spark(d, x, y, color, radius) {
  d.line([x - radius, y], [x + radius, y], color);
  d.line([x, y - radius], [x, y + radius], color);
  d.dot(x, y, "#fff1cf");
}

function slashFrame(clip, frame) {
  const d = new Pixels(160, 96);
  const type = clip === "heavy" ? 3 : Number(clip.at(-1));
  const length = [99, 105, 124, 145][type];
  const start = [-1.2, 1.25, -1.1, -1.42][type];
  const sweep = [2.35, -2.4, 2.12, 2.84][type];
  const t = Math.min(frame, 6) / 6;
  const leading = start + sweep * Math.min(1, (frame + 1.4) / 5);
  const trailing = leading - sweep * (0.27 + Math.sin(t * Math.PI) * 0.45);
  const radiusY = [28, 31, 36, 44][type];
  const radiusX = length - 28;
  const arc = (from, to, width, color, shift = 0) => {
    const outside = [];
    const inside = [];
    for (let i = 0; i <= 22; i++) {
      const t = i / 22;
      const angle = from + (to - from) * t;
      const depth = width * Math.sin(t * Math.PI);
      outside.push([25 + Math.cos(angle) * (radiusX + shift), 48 + Math.sin(angle) * (radiusY + shift)]);
      inside.unshift([25 + Math.cos(angle) * (radiusX - depth + shift), 48 + Math.sin(angle) * (radiusY - depth * 0.48 + shift)]);
    }
    d.poly([...outside, ...inside], color);
  };
  if (frame === 0) {
    const warm = type === 3 || type === 2;
    const tip = length - 1;
    d.poly([[29, 48], [tip - 22, 43], [tip, 48], [tip - 24, 53]], warm ? "#f59a4c88" : "#91d7bd88");
    d.poly([[42, 48], [tip - 22, 46], [tip - 2, 48], [tip - 24, 50]], warm ? "#ffb476" : "#b6efc2");
    d.line([tip - 49, 48], [tip - 8, 48], "#fff3ca");
  }
  if (frame < 6) {
    arc(trailing, leading, 34 - t * 25, type === 3 ? "#d961537e" : "#448b9b73", 4);
    arc(trailing + sweep * 0.06, leading, 19 - t * 13, type === 3 ? "#ff985a" : "#67c6c1");
    arc(trailing + sweep * 0.13, leading, 9 - t * 6, type === 3 ? "#ffcb7d" : "#b9e9c9", 1);
    arc(trailing + sweep * 0.21, leading, 3, "#fff3c8", 1);
    if (type >= 2) arc(trailing, leading - sweep * 0.05, 3, "#ff97558a", -14);
  }
  for (let i = 0; i < 9; i++) {
    const a = start + sweep * ((i * 17 % 29) / 29 + t * 0.1);
    const radial = 0.67 + i * 0.065 + frame * 0.028;
    const x = 25 + Math.cos(a) * radiusX * radial;
    const y = 48 + Math.sin(a) * radiusY * radial;
    const color = i % 2 ? "#f5a674" : "#defaad";
    if (i % 3 === frame % 3) spark(d, Math.round(x), Math.round(y), color, frame < 4 ? 2 : 1);
    else d.dot(x, y, frame < 5 ? color : "#77ae985e");
  }
  return d;
}

function explosion(frame) {
  const d = new Pixels(160, 96);
  const cx = 80;
  const cy = 60;
  const radius = [33, 44, 55, 67, 72, 75, 78, 81][frame];
  const blob = (width, height, count, phase) => {
    const points = [];
    for (let i = 0; i < count; i++) {
      const a = i * Math.PI * 2 / count + phase;
      const lobe = i % 2 ? 0.69 + (i * 11 % 7) / 50 : 0.93 + (i * 5 % 9) / 100;
      points.push([cx + Math.cos(a) * width * lobe, cy + Math.sin(a) * height * lobe]);
    }
    return points;
  };
  if (frame < 5) {
    d.poly(blob(radius, radius * 0.78, 24, 0.1), frame < 3 ? "#883d53" : "#61364d");
    d.poly(blob(radius * 0.85, radius * 0.68, 24, 0.28), frame < 3 ? "#e36545" : "#ae4d50");
    d.poly(blob(radius * 0.61, radius * 0.60, 18, 0.02), frame < 3 ? "#ffb56a" : "#dd784f");
    d.poly(blob(radius * 0.40, radius * 0.45, 16, 0.22), frame < 2 ? "#fff1a7" : "#ffa66c");
    if (frame < 2) d.poly(blob(radius * 0.25, radius * 0.29, 14, 0.2), "#fff8cd");
  } else {
    for (let i = 0; i < 8; i++) {
      const spread = (i - 3.5) * (7 + frame * 0.6);
      const steam = 12 - (frame - 4) * 1.8 + i % 3;
      const x = cx + spread;
      const y = cy - (frame - 3) * (4 + i % 4);
      d.poly([[x - steam, y], [x - 3, y - steam], [x + 3, y - steam - 3], [x + steam, y - 3], [x + steam - 4, y + 5], [x - 4, y + steam]], frame < 7 ? "#673a4f88" : "#5c43576d");
    }
  }
  for (let i = 0; i < 18; i++) {
    const a = i * 2.398 + frame * 0.025;
    const r = radius * (0.80 + i % 5 / 12);
    const x = cx + Math.cos(a) * r;
    const y = cy + Math.sin(a) * r * 0.72 - frame * 2;
    const color = frame < 4 ? "#ffd17c" : "#e18a67";
    if (i % 4 === 0) spark(d, Math.round(x), Math.round(y), color, frame < 4 ? 3 : 1);
    else d.line([x, y], [x + Math.cos(a) * 4, y + Math.sin(a) * 4], color);
  }
  return d;
}

function shieldFrame(clip, frame) {
  const d = new Pixels(64, 64);
  const center = [32, 32];
  const amber = clip === "shield_break";
  const radius = clip === "shield_pickup" ? 11 + frame * 3 : 18 + frame * 2;
  const color = amber ? "#f8b476" : "#83e6d6";
  const glow = amber ? "#d88d817c" : "#78bfc47b";
  for (let sector = 0; sector < 6; sector++) {
    if (amber && frame > 0 && (sector + frame) % 4 === 1) continue;
    const a = sector * Math.PI / 3;
    const b = a + Math.PI / 3 - (amber ? 0.14 + frame * 0.04 : 0.015);
    const point = (a, r) => [center[0] + Math.cos(a) * r, center[1] + Math.sin(a) * r];
    const from = point(a, radius - 1);
    const to = point(b, radius - 1);
    d.line(point(a, radius + 2), point(b, radius + 2), glow, 2);
    if (frame <= 4 || sector % 2) d.line(from, to, color, frame < 2 ? 2 : 1);
    if (amber || sector % 2 === 0) {
      const position = point(a + 0.1 * frame, Math.min(30, radius + 2 + 2 * frame));
      spark(d, Math.round(position[0]), Math.round(position[1]), color, 2);
    }
  }
  return d;
}

function projectileFrame(clip, frame) {
  const d = new Pixels(32, 24);
  if (clip === "idle") {
    d.poly([[2, 12], [13, 8], [23, 9], [28, 12], [23, 15], [11, 16]], "#793b947d");
    d.poly([[6 + frame, 12], [15, 10], [23, 10], [26, 12], [23, 14], [15, 13]], "#d89ae5", "#41304d");
    d.line([15 - frame, 12], [24, 12], "#ffe3f2");
    d.dot(10 - frame, 11 + frame % 2, "#f2aacf");
  } else {
    for (let i = 0; i < 7; i++) {
      const a = i * 2.4;
      const radius = 2 + frame * 2 + i % 3;
      spark(d, Math.round(16 + Math.cos(a) * radius), Math.round(12 + Math.sin(a) * radius), "#ebb4ef", frame < 2 ? 2 : 1);
    }
  }
  return d;
}

function makeSheet(name, cellWidth, cellHeight, columns, clips, draw, minimumRows = 1) {
  const frames = Object.entries(clips).flatMap(([clip, count]) =>
    Array.from({ length: count }, (_, i) => draw(clip, i)));
  const rows = Math.max(minimumRows, Math.ceil(frames.length / columns));
  const sheet = new Pixels(cellWidth * columns, cellHeight * rows);
  frames.forEach((frame, i) => sheet.place(frame, (i % columns) * cellWidth, Math.floor(i / columns) * cellHeight));
  sheet.save(name);
}

const samuraiClips = {
  idle: 6, run: 8, jump: 3, fall: 3,
  light_0: 8, light_1: 8, light_2: 8, heavy_windup: 4, heavy: 7, death: 7,
};
const onmyojiClips = { idle: 6, run: 8, jump: 3, fall: 3, light_0: 8, levitate: 8, death: 7 };
makeSheet("samurai", 64, 64, 8, samuraiClips, (clip, frame) => actorFrame("player", clip, frame));
makeSheet("samurai_crimson", 64, 64, 8, samuraiClips, (clip, frame) => actorFrame("player", clip, frame, crimsonSamurai));
makeSheet("onmyoji", 64, 64, 8, onmyojiClips, (clip, frame) => onmyojiFrame(clip, frame, indigoOnmyoji), 8);
makeSheet("onmyoji_moon", 64, 64, 8, onmyojiClips, (clip, frame) => onmyojiFrame(clip, frame, moonOnmyoji), 8);

for (const role of ["melee", "ranged", "bomber"]) {
  const clips = { idle: 6, walk: 8, attack_windup: 5, attack: 6, death: 7 };
  if (role === "bomber") clips.fuse = 6;
  makeSheet(role, 64, 64, 8, clips, (clip, frame) => actorFrame(role, clip, frame));
}

makeSheet("slash", 160, 96, 4, { light_0: 7, light_1: 7, light_2: 7, heavy: 7 }, slashFrame);
makeSheet("blast", 160, 96, 4, { explode: 8 }, (_clip, frame) => explosion(frame));
makeSheet("shield", 64, 64, 6, { shield_pickup: 6, shield_absorb: 6, shield_break: 6 }, shieldFrame);
makeSheet("projectile", 32, 24, 4, { idle: 4, deflect: 5 }, projectileFrame);

