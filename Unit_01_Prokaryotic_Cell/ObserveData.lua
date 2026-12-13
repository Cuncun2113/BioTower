-- ObserveData（ModuleScript）

-- ObserveData（ModuleScript）
-- 位置：ReplicatedStorage > Observe > ObserveData
-- 作用：八个结构的名称、关键词、解释和主题色。键（Capsule、CellWall…）必须和 BuildCells 里的交互区名字一致。
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

return {
	Capsule = {
		name = "Capsule",
		keyword = "Protection",
		text = "The capsule helps protect bacteria from their surroundings.",
		color = rgb(245, 165, 150),
	},
	CellWall = {
		name = "Cell Wall",
		keyword = "Support",
		text = "The cell wall provides support and helps maintain the cell’s shape.",
		color = rgb(240, 205, 110),
	},
	PlasmaMembrane = {
		name = "Plasma Membrane",
		keyword = "Transport",
		text = "The plasma membrane controls what enters and leaves the cell.",
		color = rgb(235, 160, 95),
	},
	Nucleoid = {
		name = "DNA (Nucleoid)",
		keyword = "Genetic Information",
		text = "DNA stores the genetic information needed for cell activities.",
		color = rgb(245, 205, 100),
	},
	Ribosome = {
		name = "Ribosome",
		keyword = "Protein Production",
		text = "Ribosomes make proteins by joining amino acids together.",
		color = rgb(120, 150, 215),
	},
	Mesosome = {
		name = "Mesosome",
		keyword = "Traditional Model",
		text = "Mesosomes were described in older bacterial cell models, but are now considered artifacts of sample preparation rather than normal cell structures.",
		color = rgb(110, 190, 120),
	},
	Cytoplasm = {
		name = "Cytoplasm",
		keyword = "Reaction Environment",
		text = "The cytoplasm provides an environment where many cell reactions take place.",
		color = rgb(170, 215, 240),
	},
	Flagellum = {
		name = "Bacterial Flagellum",
		keyword = "Movement",
		text = "The flagellum rotates to help bacteria move.",
		color = rgb(235, 110, 100),
	},
}
