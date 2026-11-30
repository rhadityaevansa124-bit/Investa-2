extends RefCounted
## Data frame animasi karakter (dibuat otomatis oleh tools/build_anim.py dari sprite sheet).
## r = kotak frame di atlas, o = pojok kiri-atas gambar relatif titik pijak (tengah-bawah kaki, px frame),
## ht/eye/neck/chest = titik kepala/mata/leher/dada relatif titik pijak (untuk aksesoris Toko),
## k = skala px frame -> layar, ka = skala lama (px sprite lama) yang dipakai gambar aksesoris.

const CHARS := {
	"boy": {"tex": "anim_boy", "k": 0.9124, "ka": 0.54688, "old_h": 320.0, "head_w": 102.8, "anims": {
		"idle": [
			{"r": Rect2(0, 0, 113, 191), "o": Vector2(-56.0, -189), "ht": Vector2(-0.3, -187), "eye": Vector2(10.6, -116.1), "gap": 29.1, "neck": Vector2(-1.6, -85.1), "chest": Vector2(-5.3, -67.1), "face": 1, "acc": 1},
			{"r": Rect2(115, 0, 114, 194), "o": Vector2(-56.3, -192), "ht": Vector2(0.7, -190), "eye": Vector2(9.6, -116.8), "gap": 28.4, "neck": Vector2(-0.5, -88.1), "chest": Vector2(-4.3, -70.1), "face": 1, "acc": 1},
			{"r": Rect2(231, 0, 112, 194), "o": Vector2(-56.2, -192), "ht": Vector2(0.0, -190), "eye": Vector2(6.2, -121.1), "gap": 29.3, "neck": Vector2(-1.2, -88.1), "chest": Vector2(-5.0, -70.1), "face": 1, "acc": 1},
			{"r": Rect2(345, 0, 112, 193), "o": Vector2(-56.6, -191), "ht": Vector2(-1.1, -189), "eye": Vector2(-3.9, -129.9), "gap": 10.2, "neck": Vector2(-2.4, -87.1), "chest": Vector2(-6.1, -69.1), "face": 1, "acc": 1},
		],
		"walk": [
			{"r": Rect2(459, 0, 98, 181), "o": Vector2(-45.2, -179), "ht": Vector2(2.2, -177), "eye": Vector2(14.8, -121.3), "gap": 10.2, "neck": Vector2(0.9, -75.1), "chest": Vector2(-2.8, -57.1), "face": 1, "acc": 1},
			{"r": Rect2(559, 0, 95, 180), "o": Vector2(-45.4, -178), "ht": Vector2(0.2, -176), "eye": Vector2(12.2, -120.2), "gap": 10.2, "neck": Vector2(-1.0, -74.1), "chest": Vector2(-4.8, -56.1), "face": 1, "acc": 1},
			{"r": Rect2(656, 0, 97, 182), "o": Vector2(-44.6, -180), "ht": Vector2(1.5, -178), "eye": Vector2(-3.9, -122.9), "gap": 17.7, "neck": Vector2(0.3, -76.1), "chest": Vector2(-3.4, -58.1), "face": 1, "acc": 1},
			{"r": Rect2(755, 0, 101, 183), "o": Vector2(-46.3, -181), "ht": Vector2(0.8, -179), "eye": Vector2(16.3, -121.4), "gap": 10.2, "neck": Vector2(-0.4, -77.1), "chest": Vector2(-4.2, -59.1), "face": 1, "acc": 1},
			{"r": Rect2(858, 0, 106, 184), "o": Vector2(-48.5, -182), "ht": Vector2(4.5, -180), "eye": Vector2(12.4, -123.2), "gap": 11.8, "neck": Vector2(3.2, -78.1), "chest": Vector2(-0.5, -60.1), "face": 1, "acc": 1},
		],
		"run": [
			{"r": Rect2(0, 196, 125, 182), "o": Vector2(-59.0, -180), "ht": Vector2(6.7, -178), "eye": Vector2(9.1, -118.3), "gap": 10.2, "neck": Vector2(5.4, -76.1), "chest": Vector2(1.7, -58.1), "face": 1, "acc": 1},
			{"r": Rect2(127, 196, 122, 190), "o": Vector2(-61.3, -188), "ht": Vector2(6.1, -186), "eye": Vector2(10.7, -127.2), "gap": 12.9, "neck": Vector2(4.8, -84.1), "chest": Vector2(1.1, -66.1), "face": 1, "acc": 1},
			{"r": Rect2(251, 196, 124, 192), "o": Vector2(-58.6, -190), "ht": Vector2(7.4, -188), "eye": Vector2(24.4, -116.0), "gap": 23.0, "neck": Vector2(6.2, -86.1), "chest": Vector2(2.4, -68.1), "face": 1, "acc": 1},
		],
		"jump": [
			{"r": Rect2(377, 196, 95, 152), "o": Vector2(-42.1, -150), "ht": Vector2(3.8, -148), "eye": Vector2(4.8, -98.0), "gap": 10.2, "neck": Vector2(2.5, -46.1), "chest": Vector2(-1.2, -28.1), "face": 1, "acc": 1},
			{"r": Rect2(474, 196, 91, 156), "o": Vector2(-43.4, -154), "ht": Vector2(1.3, -152), "eye": Vector2(-1.0, -96.7), "gap": 14.7, "neck": Vector2(0.0, -50.1), "chest": Vector2(-3.7, -32.1), "face": 1, "acc": 1},
			{"r": Rect2(567, 196, 95, 167), "o": Vector2(-48.0, -165), "ht": Vector2(-2.2, -163), "eye": Vector2(2.7, -114.8), "gap": 10.2, "neck": Vector2(-3.4, -61.1), "chest": Vector2(-7.2, -43.1), "face": 1, "acc": 1},
			{"r": Rect2(664, 196, 96, 157), "o": Vector2(-43.7, -155), "ht": Vector2(2.3, -153), "eye": Vector2(4.0, -104.4), "gap": 10.2, "neck": Vector2(1.1, -51.1), "chest": Vector2(-2.7, -33.1), "face": 1, "acc": 1},
			{"r": Rect2(762, 196, 101, 155), "o": Vector2(-44.8, -153), "ht": Vector2(6.0, -151), "eye": Vector2(15.5, -93.9), "gap": 29.6, "neck": Vector2(4.7, -49.1), "chest": Vector2(1.0, -31.1), "face": 1, "acc": 1},
		],
		"turn": [
			{"r": Rect2(865, 196, 89, 165), "o": Vector2(-43.9, -163), "ht": Vector2(0.6, -161), "eye": Vector2(-6.7, -112.7), "gap": 10.2, "neck": Vector2(-0.7, -59.1), "chest": Vector2(-4.4, -41.1), "face": 1, "acc": 1},
			{"r": Rect2(0, 390, 85, 161), "o": Vector2(-38.5, -159), "ht": Vector2(2.3, -157), "eye": Vector2(10.1, -107.4), "gap": 10.2, "neck": Vector2(1.1, -55.1), "chest": Vector2(-2.7, -37.1), "face": 1, "acc": 1},
			{"r": Rect2(87, 390, 85, 165), "o": Vector2(-38.5, -163), "ht": Vector2(1.4, -161), "eye": Vector2(19.5, -111.1), "gap": 10.2, "neck": Vector2(0.2, -59.1), "chest": Vector2(-3.5, -41.1), "face": 1, "acc": 1},
			{"r": Rect2(174, 390, 75, 161), "o": Vector2(-37.6, -159), "ht": Vector2(-0.3, -157), "eye": Vector2(6.0, -88.1), "gap": 29.3, "neck": Vector2(-1.5, -55.1), "chest": Vector2(-5.3, -37.1), "face": 0, "acc": 1},
			{"r": Rect2(251, 390, 85, 170), "o": Vector2(-40.7, -168), "ht": Vector2(-1.5, -166), "eye": Vector2(4.7, -97.1), "gap": 29.3, "neck": Vector2(-2.7, -64.1), "chest": Vector2(-6.5, -46.1), "face": 0, "acc": 1},
		],
		"hurt": [
			{"r": Rect2(338, 390, 102, 160), "o": Vector2(-46.1, -158), "ht": Vector2(5.5, -156), "eye": Vector2(4.5, -103.4), "gap": 10.2, "neck": Vector2(4.3, -54.1), "chest": Vector2(0.5, -36.1), "face": 1, "acc": 1},
			{"r": Rect2(442, 390, 124, 153), "o": Vector2(-54.3, -151), "ht": Vector2(6.7, -144), "eye": Vector2(19.8, -94.1), "gap": 31.4, "neck": Vector2(5.5, -42.1), "chest": Vector2(1.7, -24.1), "face": 1, "acc": 1},
			{"r": Rect2(568, 390, 112, 122), "o": Vector2(-50.5, -120), "ht": Vector2(-7.9, -118), "eye": Vector2(-1.6, -49.1), "gap": 29.3, "neck": Vector2(-9.1, -16.1), "chest": Vector2(-12.8, 1.9), "face": 1, "acc": 1},
		],
		"celebrate": [
			{"r": Rect2(682, 390, 98, 172), "o": Vector2(-54.3, -170), "ht": Vector2(-2.7, -168), "eye": Vector2(-8.3, -123.7), "gap": 10.5, "neck": Vector2(-3.9, -66.1), "chest": Vector2(-7.6, -48.1), "face": 1, "acc": 1},
			{"r": Rect2(782, 390, 104, 188), "o": Vector2(-46.8, -186), "ht": Vector2(-6.3, -184), "eye": Vector2(10.5, -131.4), "gap": 32.2, "neck": Vector2(-7.5, -82.1), "chest": Vector2(-11.3, -64.1), "face": 1, "acc": 1},
		],
	}},
	"girl": {"tex": "anim_girl", "k": 0.9125, "ka": 0.56106, "old_h": 303.0, "head_w": 103.5, "anims": {
		"idle": [
			{"r": Rect2(0, 0, 132, 186), "o": Vector2(-70.5, -184), "ht": Vector2(-17.9, -182), "eye": Vector2(18.3, -114.2), "gap": 28.1, "neck": Vector2(-21.0, -89.8), "chest": Vector2(-22.3, -72.6), "face": 1, "acc": 1},
			{"r": Rect2(134, 0, 131, 184), "o": Vector2(-65.5, -182), "ht": Vector2(-26.5, -180), "eye": Vector2(15.6, -112.8), "gap": 29.1, "neck": Vector2(-29.6, -87.8), "chest": Vector2(-30.9, -70.6), "face": 1, "acc": 1},
			{"r": Rect2(267, 0, 133, 193), "o": Vector2(-70.6, -191), "ht": Vector2(-10.9, -189), "eye": Vector2(3.7, -119.3), "gap": 81.5, "neck": Vector2(-14.0, -96.8), "chest": Vector2(-15.3, -79.6), "face": 1, "acc": 1},
			{"r": Rect2(402, 0, 129, 191), "o": Vector2(-66.0, -189), "ht": Vector2(-20.4, -187), "eye": Vector2(17.6, -114.4), "gap": 28.8, "neck": Vector2(-23.6, -94.8), "chest": Vector2(-24.8, -77.6), "face": 1, "acc": 1},
		],
		"walk": [
			{"r": Rect2(533, 0, 113, 183), "o": Vector2(-58.4, -181), "ht": Vector2(-11.3, -179), "eye": Vector2(3.9, -117.5), "gap": 47.1, "neck": Vector2(-14.4, -86.8), "chest": Vector2(-15.7, -69.6), "face": 1, "acc": 1},
			{"r": Rect2(648, 0, 101, 184), "o": Vector2(-53.5, -182), "ht": Vector2(-19.7, -180), "eye": Vector2(4.7, -122.2), "gap": 44.3, "neck": Vector2(-22.8, -87.8), "chest": Vector2(-24.1, -70.6), "face": 1, "acc": 1},
			{"r": Rect2(751, 0, 112, 189), "o": Vector2(-57.0, -187), "ht": Vector2(-20.6, -185), "eye": Vector2(3.8, -116.1), "gap": 45.0, "neck": Vector2(-23.7, -92.8), "chest": Vector2(-25.0, -75.6), "face": 1, "acc": 1},
			{"r": Rect2(865, 0, 117, 189), "o": Vector2(-59.9, -187), "ht": Vector2(-14.4, -185), "eye": Vector2(5.7, -121.6), "gap": 46.4, "neck": Vector2(-17.5, -92.8), "chest": Vector2(-18.8, -75.6), "face": 1, "acc": 1},
			{"r": Rect2(0, 195, 118, 185), "o": Vector2(-60.8, -183), "ht": Vector2(-12.3, -181), "eye": Vector2(3.4, -111.5), "gap": 40.8, "neck": Vector2(-15.5, -88.8), "chest": Vector2(-16.7, -71.6), "face": 1, "acc": 1},
		],
		"run": [
			{"r": Rect2(120, 195, 136, 185), "o": Vector2(-71.2, -183), "ht": Vector2(-14.2, -181), "eye": Vector2(0.1, -113.8), "gap": 48.0, "neck": Vector2(-17.3, -88.8), "chest": Vector2(-18.6, -71.6), "face": 1, "acc": 1},
			{"r": Rect2(258, 195, 130, 188), "o": Vector2(-65.6, -186), "ht": Vector2(-21.8, -184), "eye": Vector2(1.2, -114.8), "gap": 45.1, "neck": Vector2(-25.0, -91.8), "chest": Vector2(-26.2, -74.6), "face": 1, "acc": 1},
			{"r": Rect2(390, 195, 136, 191), "o": Vector2(-68.1, -189), "ht": Vector2(-13.9, -187), "eye": Vector2(2.8, -120.7), "gap": 47.4, "neck": Vector2(-17.0, -94.8), "chest": Vector2(-18.3, -77.6), "face": 1, "acc": 1},
		],
		"jump": [
			{"r": Rect2(528, 195, 127, 163), "o": Vector2(-66.2, -161), "ht": Vector2(-15.7, -159), "eye": Vector2(26.6, -94.2), "gap": 23.5, "neck": Vector2(-18.8, -66.8), "chest": Vector2(-20.1, -49.6), "face": 1, "acc": 1},
			{"r": Rect2(657, 195, 122, 165), "o": Vector2(-62.7, -163), "ht": Vector2(-6.2, -161), "eye": Vector2(5.7, -102.1), "gap": 75.4, "neck": Vector2(-9.3, -68.8), "chest": Vector2(-10.6, -51.6), "face": 1, "acc": 1},
			{"r": Rect2(781, 195, 141, 181), "o": Vector2(-68.9, -179), "ht": Vector2(-4.4, -177), "eye": Vector2(10.4, -110.6), "gap": 65.2, "neck": Vector2(-7.5, -84.8), "chest": Vector2(-8.8, -67.6), "face": 1, "acc": 1},
			{"r": Rect2(0, 388, 128, 183), "o": Vector2(-67.2, -181), "ht": Vector2(-11.7, -179), "eye": Vector2(41.8, -107.9), "gap": 11.2, "neck": Vector2(-14.8, -86.8), "chest": Vector2(-16.1, -69.6), "face": 1, "acc": 1},
		],
		"turn": [
			{"r": Rect2(130, 388, 127, 185), "o": Vector2(-75.6, -183), "ht": Vector2(-18.6, -181), "eye": Vector2(11.3, -115.7), "gap": 25.2, "neck": Vector2(-21.8, -88.8), "chest": Vector2(-23.0, -71.6), "face": 1, "acc": 1},
			{"r": Rect2(259, 388, 97, 182), "o": Vector2(-48.5, -180), "ht": Vector2(-21.2, -178), "eye": Vector2(-3.1, -117.5), "gap": 40.1, "neck": Vector2(-24.3, -85.8), "chest": Vector2(-25.6, -68.6), "face": 1, "acc": 1},
			{"r": Rect2(358, 388, 104, 182), "o": Vector2(-54.0, -180), "ht": Vector2(-15.9, -178), "eye": Vector2(9.5, -111.2), "gap": 34.2, "neck": Vector2(-19.0, -85.8), "chest": Vector2(-20.3, -68.6), "face": 1, "acc": 1},
			{"r": Rect2(464, 388, 113, 182), "o": Vector2(-55.5, -180), "ht": Vector2(-4.8, -178), "eye": Vector2(0.3, -122.7), "gap": 29.5, "neck": Vector2(-7.9, -85.8), "chest": Vector2(-9.2, -68.6), "face": 0, "acc": 1},
		],
		"hurt": [
			{"r": Rect2(579, 388, 124, 183), "o": Vector2(-56.4, -181), "ht": Vector2(-3.8, -167), "eye": Vector2(20.6, -110.5), "gap": 22.0, "neck": Vector2(-7.0, -74.8), "chest": Vector2(-8.2, -57.6), "face": 1, "acc": 1},
			{"r": Rect2(705, 388, 138, 171), "o": Vector2(-62.0, -169), "ht": Vector2(-13.0, -165), "eye": Vector2(-8.0, -109.7), "gap": 29.5, "neck": Vector2(-16.2, -72.8), "chest": Vector2(-17.4, -55.6), "face": 1, "acc": 1},
			{"r": Rect2(845, 388, 110, 152), "o": Vector2(-63.8, -150), "ht": Vector2(-2.4, -148), "eye": Vector2(4.1, -89.8), "gap": 40.5, "neck": Vector2(-5.5, -55.8), "chest": Vector2(-6.8, -38.6), "face": 1, "acc": 1},
		],
		"celebrate": [
			{"r": Rect2(0, 575, 147, 173), "o": Vector2(-89.7, -171), "ht": Vector2(0.0, -169), "eye": Vector2(-21.1, -103.6), "gap": 13.5, "neck": Vector2(-3.1, -76.8), "chest": Vector2(-4.4, -59.6), "face": 1, "acc": 1},
			{"r": Rect2(149, 575, 116, 182), "o": Vector2(-54.5, -180), "ht": Vector2(-19.7, -178), "eye": Vector2(-32.5, -120.4), "gap": 10.3, "neck": Vector2(-22.8, -85.8), "chest": Vector2(-24.1, -68.6), "face": 1, "acc": 1},
		],
	}},
	"explorer": {"tex": "anim_explorer", "k": 0.9441, "ka": 0.58923, "old_h": 297.0, "head_w": 79.6, "anims": {
		"idle": [
			{"r": Rect2(0, 0, 107, 185), "o": Vector2(-52.0, -183), "ht": Vector2(4.1, -181), "eye": Vector2(16.7, -116.0), "gap": 22.4, "neck": Vector2(1.9, -92.4), "chest": Vector2(-5.5, -74.9), "face": 1, "acc": 1},
			{"r": Rect2(109, 0, 107, 185), "o": Vector2(-53.4, -183), "ht": Vector2(3.4, -181), "eye": Vector2(15.4, -115.7), "gap": 21.3, "neck": Vector2(1.3, -92.4), "chest": Vector2(-6.1, -74.9), "face": 1, "acc": 1},
			{"r": Rect2(218, 0, 105, 185), "o": Vector2(-51.8, -183), "ht": Vector2(3.9, -181), "eye": Vector2(16.0, -116.7), "gap": 21.8, "neck": Vector2(1.7, -92.4), "chest": Vector2(-5.7, -74.9), "face": 1, "acc": 1},
			{"r": Rect2(325, 0, 105, 185), "o": Vector2(-51.6, -183), "ht": Vector2(4.3, -181), "eye": Vector2(16.4, -117.1), "gap": 21.7, "neck": Vector2(2.1, -92.4), "chest": Vector2(-5.3, -74.9), "face": 1, "acc": 1},
		],
		"walk": [
			{"r": Rect2(432, 0, 100, 176), "o": Vector2(-47.6, -174), "ht": Vector2(4.8, -172), "eye": Vector2(17.5, -110.2), "gap": 9.6, "neck": Vector2(2.7, -83.4), "chest": Vector2(-4.7, -65.9), "face": 1, "acc": 1},
			{"r": Rect2(534, 0, 97, 174), "o": Vector2(-46.1, -172), "ht": Vector2(5.5, -170), "eye": Vector2(25.7, -117.6), "gap": 6.7, "neck": Vector2(3.4, -81.4), "chest": Vector2(-4.1, -63.9), "face": 1, "acc": 1},
			{"r": Rect2(633, 0, 96, 177), "o": Vector2(-48.1, -175), "ht": Vector2(3.2, -173), "eye": Vector2(24.0, -120.0), "gap": 6.7, "neck": Vector2(1.1, -84.4), "chest": Vector2(-6.3, -66.9), "face": 1, "acc": 1},
			{"r": Rect2(731, 0, 96, 176), "o": Vector2(-45.3, -174), "ht": Vector2(4.9, -172), "eye": Vector2(21.3, -112.2), "gap": 9.6, "neck": Vector2(2.8, -83.4), "chest": Vector2(-4.7, -65.9), "face": 1, "acc": 1},
			{"r": Rect2(829, 0, 97, 175), "o": Vector2(-47.9, -173), "ht": Vector2(2.6, -171), "eye": Vector2(24.0, -118.6), "gap": 6.7, "neck": Vector2(0.5, -82.4), "chest": Vector2(-6.9, -64.9), "face": 1, "acc": 1},
		],
		"run": [
			{"r": Rect2(0, 187, 112, 173), "o": Vector2(-57.4, -171), "ht": Vector2(19.0, -169), "eye": Vector2(16.9, -110.3), "gap": 34.8, "neck": Vector2(16.9, -80.4), "chest": Vector2(9.4, -62.9), "face": 1, "acc": 1},
			{"r": Rect2(114, 187, 95, 172), "o": Vector2(-47.5, -170), "ht": Vector2(10.9, -168), "eye": Vector2(22.7, -105.8), "gap": 9.6, "neck": Vector2(8.8, -79.4), "chest": Vector2(1.4, -61.9), "face": 1, "acc": 1},
			{"r": Rect2(211, 187, 103, 171), "o": Vector2(-46.6, -169), "ht": Vector2(8.8, -167), "eye": Vector2(21.4, -104.3), "gap": 9.6, "neck": Vector2(6.7, -78.4), "chest": Vector2(-0.7, -60.9), "face": 1, "acc": 1},
			{"r": Rect2(316, 187, 99, 171), "o": Vector2(-53.2, -169), "ht": Vector2(11.2, -167), "eye": Vector2(15.8, -119.1), "gap": 27.0, "neck": Vector2(9.1, -78.4), "chest": Vector2(1.7, -60.9), "face": 1, "acc": 1},
			{"r": Rect2(417, 187, 99, 160), "o": Vector2(-45.6, -158), "ht": Vector2(10.6, -156), "eye": Vector2(25.5, -97.4), "gap": 6.7, "neck": Vector2(8.4, -67.4), "chest": Vector2(1.0, -49.9), "face": 1, "acc": 1},
		],
		"jump": [
			{"r": Rect2(518, 187, 109, 169), "o": Vector2(-52.9, -167), "ht": Vector2(6.3, -165), "eye": Vector2(20.7, -100.9), "gap": 20.5, "neck": Vector2(4.2, -76.4), "chest": Vector2(-3.2, -58.9), "face": 1, "acc": 1},
			{"r": Rect2(629, 187, 101, 159), "o": Vector2(-48.5, -157), "ht": Vector2(4.3, -155), "eye": Vector2(18.8, -93.5), "gap": 20.9, "neck": Vector2(2.2, -66.4), "chest": Vector2(-5.2, -48.9), "face": 1, "acc": 1},
			{"r": Rect2(732, 187, 102, 161), "o": Vector2(-51.9, -159), "ht": Vector2(-0.4, -157), "eye": Vector2(15.8, -95.1), "gap": 20.3, "neck": Vector2(-2.5, -68.4), "chest": Vector2(-10.0, -50.9), "face": 1, "acc": 1},
			{"r": Rect2(836, 187, 104, 162), "o": Vector2(-49.9, -160), "ht": Vector2(4.6, -158), "eye": Vector2(16.6, -93.7), "gap": 20.9, "neck": Vector2(2.5, -69.4), "chest": Vector2(-4.9, -51.9), "face": 1, "acc": 1},
			{"r": Rect2(0, 362, 107, 171), "o": Vector2(-49.2, -169), "ht": Vector2(8.2, -167), "eye": Vector2(18.0, -100.0), "gap": 21.1, "neck": Vector2(6.1, -78.4), "chest": Vector2(-1.3, -60.9), "face": 1, "acc": 1},
		],
		"turn": [
			{"r": Rect2(109, 362, 95, 177), "o": Vector2(-48.3, -175), "ht": Vector2(5.9, -173), "eye": Vector2(16.5, -111.0), "gap": 19.7, "neck": Vector2(3.8, -84.4), "chest": Vector2(-3.6, -66.9), "face": 1, "acc": 1},
			{"r": Rect2(206, 362, 98, 174), "o": Vector2(-47.3, -172), "ht": Vector2(4.2, -170), "eye": Vector2(16.8, -109.9), "gap": 19.9, "neck": Vector2(2.1, -81.4), "chest": Vector2(-5.4, -63.9), "face": 1, "acc": 1},
			{"r": Rect2(306, 362, 91, 181), "o": Vector2(-40.9, -179), "ht": Vector2(4.2, -177), "eye": Vector2(25.3, -124.7), "gap": 6.7, "neck": Vector2(2.0, -88.4), "chest": Vector2(-5.4, -70.9), "face": 1, "acc": 1},
			{"r": Rect2(399, 362, 101, 180), "o": Vector2(-51.5, -178), "ht": Vector2(0.3, -176), "eye": Vector2(0.8, -115.5), "gap": 19.1, "neck": Vector2(-1.9, -87.4), "chest": Vector2(-9.3, -69.9), "face": 0, "acc": 1},
			{"r": Rect2(502, 362, 102, 181), "o": Vector2(-50.7, -179), "ht": Vector2(0.6, -177), "eye": Vector2(1.1, -116.5), "gap": 19.1, "neck": Vector2(-1.5, -88.4), "chest": Vector2(-9.0, -70.9), "face": 0, "acc": 1},
		],
		"hurt": [
			{"r": Rect2(606, 362, 103, 178), "o": Vector2(-50.5, -176), "ht": Vector2(3.6, -174), "eye": Vector2(15.1, -113.0), "gap": 20.1, "neck": Vector2(1.5, -85.4), "chest": Vector2(-5.9, -67.9), "face": 1, "acc": 1},
			{"r": Rect2(711, 362, 108, 166), "o": Vector2(-55.5, -164), "ht": Vector2(-5.1, -162), "eye": Vector2(10.7, -104.9), "gap": 19.8, "neck": Vector2(-7.2, -73.4), "chest": Vector2(-14.7, -55.9), "face": 1, "acc": 1},
			{"r": Rect2(821, 362, 146, 147), "o": Vector2(-61.5, -145), "ht": Vector2(-15.1, -143), "eye": Vector2(-14.5, -82.5), "gap": 19.1, "neck": Vector2(-17.2, -54.4), "chest": Vector2(-24.6, -36.9), "face": 1, "acc": 1},
			{"r": Rect2(0, 545, 133, 142), "o": Vector2(-81.7, -140), "ht": Vector2(3.8, -138), "eye": Vector2(4.3, -77.5), "gap": 19.1, "neck": Vector2(1.7, -49.4), "chest": Vector2(-5.8, -31.9), "face": 1, "acc": 1},
		],
		"celebrate": [
			{"r": Rect2(135, 545, 108, 187), "o": Vector2(-51.8, -185), "ht": Vector2(5.5, -183), "eye": Vector2(6.0, -124.6), "gap": 6.7, "neck": Vector2(3.4, -94.4), "chest": Vector2(-4.0, -76.9), "face": 1, "acc": 1},
			{"r": Rect2(245, 545, 120, 184), "o": Vector2(-59.5, -182), "ht": Vector2(2.9, -180), "eye": Vector2(6.4, -123.0), "gap": 6.7, "neck": Vector2(0.8, -91.4), "chest": Vector2(-6.6, -73.9), "face": 1, "acc": 1},
			{"r": Rect2(367, 545, 119, 195), "o": Vector2(-62.8, -193), "ht": Vector2(3.4, -191), "eye": Vector2(10.8, -125.3), "gap": 17.8, "neck": Vector2(1.3, -102.4), "chest": Vector2(-6.1, -84.9), "face": 1, "acc": 1},
			{"r": Rect2(488, 545, 130, 191), "o": Vector2(-61.2, -189), "ht": Vector2(2.9, -187), "eye": Vector2(1.2, -127.5), "gap": 6.7, "neck": Vector2(0.7, -98.4), "chest": Vector2(-6.7, -80.9), "face": 1, "acc": 1},
			{"r": Rect2(620, 545, 131, 193), "o": Vector2(-64.5, -191), "ht": Vector2(3.1, -189), "eye": Vector2(10.5, -116.6), "gap": 17.1, "neck": Vector2(1.0, -100.4), "chest": Vector2(-6.4, -82.9), "face": 1, "acc": 1},
		],
		"climb": [
			{"r": Rect2(753, 545, 142, 139), "o": Vector2(-68.6, -137), "ht": Vector2(21.3, -135), "eye": Vector2(21.9, -74.5), "gap": 19.1, "neck": Vector2(19.2, -46.4), "chest": Vector2(11.8, -28.9), "face": 1, "acc": 1},
			{"r": Rect2(0, 742, 146, 145), "o": Vector2(-75.1, -143), "ht": Vector2(19.8, -141), "eye": Vector2(20.4, -80.5), "gap": 19.1, "neck": Vector2(17.7, -52.4), "chest": Vector2(10.3, -34.9), "face": 1, "acc": 1},
			{"r": Rect2(148, 742, 119, 173), "o": Vector2(-52.7, -171), "ht": Vector2(15.8, -169), "eye": Vector2(23.4, -98.9), "gap": 20.7, "neck": Vector2(13.6, -80.4), "chest": Vector2(6.2, -62.9), "face": 1, "acc": 1},
			{"r": Rect2(269, 742, 111, 179), "o": Vector2(-50.9, -177), "ht": Vector2(9.2, -175), "eye": Vector2(21.5, -109.3), "gap": 21.5, "neck": Vector2(7.1, -86.4), "chest": Vector2(-0.4, -68.9), "face": 1, "acc": 1},
			{"r": Rect2(382, 742, 111, 185), "o": Vector2(-51.6, -183), "ht": Vector2(9.8, -181), "eye": Vector2(19.3, -114.9), "gap": 20.9, "neck": Vector2(7.7, -92.4), "chest": Vector2(0.3, -74.9), "face": 1, "acc": 1},
		],
		"interact": [
			{"r": Rect2(495, 742, 110, 195), "o": Vector2(-51.1, -193), "ht": Vector2(6.2, -191), "eye": Vector2(19.3, -123.3), "gap": 22.3, "neck": Vector2(4.0, -102.4), "chest": Vector2(-3.4, -84.9), "face": 1, "acc": 1},
			{"r": Rect2(607, 742, 109, 201), "o": Vector2(-53.8, -199), "ht": Vector2(1.0, -197), "eye": Vector2(17.4, -129.6), "gap": 22.5, "neck": Vector2(-1.1, -108.4), "chest": Vector2(-8.5, -90.9), "face": 1, "acc": 1},
			{"r": Rect2(718, 742, 144, 213), "o": Vector2(-58.1, -211), "ht": Vector2(-3.4, -209), "eye": Vector2(3.2, -147.1), "gap": 6.7, "neck": Vector2(-5.5, -120.4), "chest": Vector2(-13.0, -102.9), "face": 1, "acc": 1},
			{"r": Rect2(864, 742, 116, 211), "o": Vector2(-56.1, -209), "ht": Vector2(4.2, -207), "eye": Vector2(19.3, -135.3), "gap": 23.8, "neck": Vector2(2.0, -118.4), "chest": Vector2(-5.4, -100.9), "face": 1, "acc": 1},
		],
		"wave": [
			{"r": Rect2(0, 957, 112, 202), "o": Vector2(-54.8, -200), "ht": Vector2(5.4, -198), "eye": Vector2(20.3, -131.6), "gap": 22.6, "neck": Vector2(3.3, -109.4), "chest": Vector2(-4.2, -91.9), "face": 1, "acc": 1},
			{"r": Rect2(114, 957, 109, 202), "o": Vector2(-55.6, -200), "ht": Vector2(0.7, -198), "eye": Vector2(17.8, -130.9), "gap": 22.6, "neck": Vector2(-1.4, -109.4), "chest": Vector2(-8.8, -91.9), "face": 1, "acc": 1},
			{"r": Rect2(225, 957, 107, 201), "o": Vector2(-54.6, -199), "ht": Vector2(-0.1, -197), "eye": Vector2(17.4, -131.2), "gap": 22.8, "neck": Vector2(-2.2, -108.4), "chest": Vector2(-9.6, -90.9), "face": 1, "acc": 1},
			{"r": Rect2(334, 957, 107, 199), "o": Vector2(-54.8, -197), "ht": Vector2(-0.8, -195), "eye": Vector2(17.1, -130.2), "gap": 22.4, "neck": Vector2(-3.0, -106.4), "chest": Vector2(-10.4, -88.9), "face": 1, "acc": 1},
			{"r": Rect2(443, 957, 107, 198), "o": Vector2(-55.0, -196), "ht": Vector2(-0.7, -194), "eye": Vector2(16.9, -128.9), "gap": 22.5, "neck": Vector2(-2.8, -105.4), "chest": Vector2(-10.2, -87.9), "face": 1, "acc": 1},
			{"r": Rect2(552, 957, 107, 198), "o": Vector2(-54.2, -196), "ht": Vector2(-0.1, -194), "eye": Vector2(16.5, -128.3), "gap": 22.2, "neck": Vector2(-2.2, -105.4), "chest": Vector2(-9.6, -87.9), "face": 1, "acc": 1},
		],
	}},
}
