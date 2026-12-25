class_name Cars
extends RefCounted
## The three original cars. Profiles are [x, value] keys in metres
## (x: rear = negative, front = positive; heights from the ground).

static func all() -> Array:
	return [kaizen()]

## 90s Japanese twin-turbo coupe: boxy, sharp, long cabin
static func kaizen() -> Dictionary:
	return {
		"id": "kaizen", "name": "Kaizen RS", "tagline": "90s twin-turbo coupe",
		"length": 4.58, "wheelbase": 2.66, "wheel_shift": 0.02, "track": 0.765, "wheel_r": 0.33,
		"nose_r": 0.26, "nose_p": 4.5, "tail_r": 0.22, "tail_p": 4.5, "crown": 0.022, "flare": 0.012,
		"top": [[-2.29, 0.78], [-2.22, 0.95], [-1.95, 0.985], [-1.55, 0.995], [-1.0, 1.28], [-0.55, 1.335], [0.15, 1.34], [0.55, 1.16], [0.92, 0.96], [1.4, 0.90], [2.0, 0.845], [2.25, 0.74], [2.29, 0.60]],
		"belt": [[-2.29, 0.74], [-2.2, 0.91], [-1.6, 0.94], [0.0, 0.925], [0.92, 0.915], [1.6, 0.865], [2.1, 0.81], [2.29, 0.58]],
		"bottom": [[-2.29, 0.44], [-2.18, 0.30], [-1.95, 0.215], [1.95, 0.205], [2.18, 0.26], [2.29, 0.42]],
		"hw": [[-2.29, 0.74], [-2.15, 0.865], [-1.6, 0.885], [1.5, 0.885], [2.15, 0.86], [2.29, 0.78]],
		"hwt": [[-2.29, 0.62], [-1.6, 0.74], [-1.0, 0.665], [-0.5, 0.645], [0.3, 0.66], [0.92, 0.79], [2.29, 0.70]],
		"cabin": {"ws_base": 0.92, "ws_top": 0.2, "roof_end": -0.95, "rw_base": -1.55, "b_pillar": -0.42, "a_pillar": 0.07, "c_pillar": 0.16},
		"head": "slim", "tail": "bar", "grille": "slats", "paint": "#c41e24",
		# flush regions cut into the body surface: [x0, x1, y0, y1, |z|0, |z|1]
		"regions": [
			{"slot": 3, "box": [1.95, 2.4, 0.63, 0.80, 0.34, 0.97], "shape": [0.712, 0.655, 0.038, 0.215], "r": 0.03, "slant": -0.06},   # headlights
			{"slot": 5, "box": [2.1, 2.4, 0.49, 0.665, 0.0, 0.42], "shape": [0.575, 0.0, 0.052, 0.33], "r": 0.025, "slant": 0.0},        # grille
			{"slot": 7, "box": [2.05, 2.4, 0.27, 0.45, 0.0, 0.66], "shape": [0.36, 0.0, 0.055, 0.56], "r": 0.045, "slant": 0.0},         # lower intake
			{"slot": 4, "box": [-2.4, -2.08, 0.72, 0.895, 0.10, 0.97], "shape": [0.805, 0.56, 0.044, 0.34], "r": 0.02, "slant": -0.02},  # tail lights
		],	}

## German sport saloon: compact, notchback, boxed arches
static func brenner() -> Dictionary:
	return {
		"id": "brenner", "name": "Brenner S3", "tagline": "German sport saloon",
		"length": 4.49, "wheelbase": 2.73, "wheel_shift": 0.06, "track": 0.775, "wheel_r": 0.335,
		"nose_r": 0.30, "nose_p": 2.8, "tail_r": 0.24, "tail_p": 3.2, "crown": 0.035, "flare": 0.03,
		"top": [[-2.245, 0.84], [-2.18, 1.0], [-1.75, 1.025], [-1.33, 1.035], [-0.78, 1.36], [-0.35, 1.405], [0.25, 1.40], [0.6, 1.2], [0.98, 0.975], [1.5, 0.925], [2.0, 0.87], [2.2, 0.78], [2.245, 0.62]],
		"belt": [[-2.245, 0.80], [-2.15, 0.965], [-1.4, 0.975], [0.0, 0.95], [0.98, 0.94], [1.7, 0.89], [2.15, 0.83], [2.245, 0.60]],
		"bottom": [[-2.245, 0.46], [-2.12, 0.31], [-1.9, 0.22], [1.9, 0.21], [2.12, 0.26], [2.245, 0.43]],
		"hw": [[-2.245, 0.76], [-2.1, 0.87], [-1.5, 0.89], [1.4, 0.89], [2.1, 0.865], [2.245, 0.79]],
		"hwt": [[-2.245, 0.66], [-1.35, 0.78], [-0.8, 0.68], [-0.3, 0.665], [0.4, 0.675], [0.98, 0.8], [2.245, 0.72]],
		"cabin": {"ws_base": 0.98, "ws_top": 0.25, "roof_end": -0.78, "rw_base": -1.33, "b_pillar": -0.18, "a_pillar": 0.07, "c_pillar": 0.12},
		"head": "twin", "tail": "wrap", "grille": "twin_kidney_free", "paint": "#1d3f8a",
	}

## American retro muscle fastback: long hood, short deck, wide
static func stallworth() -> Dictionary:
	return {
		"id": "stallworth", "name": "Stallworth V8", "tagline": "Retro muscle fastback",
		"length": 4.76, "wheelbase": 2.78, "wheel_shift": -0.12, "track": 0.80, "wheel_r": 0.34,
		"nose_r": 0.22, "nose_p": 4.0, "tail_r": 0.20, "tail_p": 4.0, "crown": 0.045, "flare": 0.02,
		"top": [[-2.38, 0.84], [-2.32, 0.965], [-2.05, 0.98], [-1.75, 0.995], [-0.75, 1.30], [-0.3, 1.335], [0.05, 1.33], [0.45, 1.12], [0.62, 1.0], [1.4, 0.975], [2.1, 0.955], [2.33, 0.9], [2.38, 0.68]],
		"belt": [[-2.38, 0.80], [-2.3, 0.935], [-1.7, 0.955], [0.0, 0.95], [0.62, 0.95], [1.6, 0.94], [2.3, 0.89], [2.38, 0.66]],
		"bottom": [[-2.38, 0.46], [-2.28, 0.32], [-2.05, 0.235], [2.05, 0.23], [2.28, 0.29], [2.38, 0.44]],
		"hw": [[-2.38, 0.80], [-2.25, 0.91], [-1.6, 0.925], [1.5, 0.915], [2.25, 0.895], [2.38, 0.84]],
		"hwt": [[-2.38, 0.68], [-1.75, 0.78], [-0.75, 0.665], [-0.2, 0.655], [0.4, 0.68], [0.62, 0.80], [2.38, 0.76]],
		"cabin": {"ws_base": 0.62, "ws_top": 0.05, "roof_end": -0.75, "rw_base": -1.75, "b_pillar": -0.68, "a_pillar": 0.07, "c_pillar": 0.2},
		"head": "round", "tail": "wide", "grille": "mesh", "paint": "#e7e2d3",
	}
