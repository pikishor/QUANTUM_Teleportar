extends RefCounted
## w150: lettering as geometry for car numbers, destination blinds and station boards: a 5 x 7 dot font, runs of dots merged into flat quads, in the same merged mesh as the thing it is on
## (no texture, no Label3D, no draw call).

const MB := preload("res://scripts/world/mesh_builder.gd")
const FONT := {
	"A": "0E11111F111111", "B": "1E11111E11111E", "C": "0E11101010110E", "D": "1E11111111111E", "E": "1F10101E10101F", "F": "1F10101E101010", "G": "0E11101711110F", "H": "1111111F111111",
	"I": "0E04040404040E", "J": "0702020202120C", "K": "11121418141211", "L": "1010101010101F", "M": "111B1515111111", "N": "11191513111111", "O": "0E11111111110E", "P": "1E11111E101010",
	"Q": "0E11111115120D", "R": "1E11111E141211", "S": "0F10100E01011E", "T": "1F040404040404", "U": "1111111111110E", "V": "11111111110A04", "W": "11111115151B11", "X": "11110A040A1111",
	"Y": "11110A04040404", "Z": "1F01020408101F", "0": "0E11131519110E", "1": "040C040404040E", "2": "0E11010204081F", "3": "1F02040201110E", "4": "02060A121F0202", "5": "1F101E0101110E",
	"6": "0608101E11110E", "7": "1F010204080808", "8": "0E11110E11110E", "9": "0E11110F01020C", "-": "0000001F000000", ".": "00000000000C0C", ":": "000C0C000C0C00", ">": "08040201020408", "/": "01010204081010",
}


static func width(text: String, h: float) -> float:
	return float(text.length()) * h * 6.0 / 7.0 - h / 7.0


## Writes `text` of height `h` on the plane through `at` (the middle of the text), reading along `right`, facing `right` x up. Returns nothing; the quads go to `mb`.
static func put(mb: MB, text: String, at: Vector3, right: Vector3, h: float, col: Color, up := Vector3.UP) -> void:
	var px := h / 7.0
	var n := right.cross(up).normalized()
	var o := at - right * width(text, h) * 0.5 - up * h * 0.5
	for i in text.length():
		var g: String = FONT.get(text[i], "")
		if g == "":
			continue
		var gx := float(i) * px * 6.0
		for row in 7:
			var bits := g.substr(row * 2, 2).hex_to_int()
			var c := 0
			while c < 5:
				if bits & (1 << (4 - c)):
					var c0 := c
					while c < 5 and bits & (1 << (4 - c)):
						c += 1
					var y0 := float(6 - row) * px
					var a := o + right * (gx + float(c0) * px) + up * y0
					var b := o + right * (gx + float(c) * px) + up * y0
					mb.quad(a, b, b + up * px, a + up * px, n, col)
				else:
					c += 1
