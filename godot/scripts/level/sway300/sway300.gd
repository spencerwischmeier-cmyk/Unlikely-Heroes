extends Node
## sway300 (H102, 2026-12-12): moving dressing never passes through things. wind225's sway (flags, bunting, cloth,
## planters, garden beds, tarps) was swept against the still scenery round it at every swing extreme and in the strongest
## gust (sway300_probe.gd). Where a piece's tip went into a pole, box, rail, sign or crate, that piece now sways less
## right there: its material gets a copy of its own shader with a damp zone round the spot it hit (the same motion,
## scaled by k inside r of the spot, back to full over the next 0.4 m). Nothing new is drawn and no motion is removed
## anywhere else. Zones come from tools/sway300_zones.py over the probe's TSV; pieces whose obstacle sways with them
## (a lamp's own shade, cloth on cloth, plant on plant) are left alone. Machinery, carried crates, the dock gate and pad
## parts that pass into things do so by design or while hidden (see the report). `--no-sway300` leaves it out; PC only.
const S498 := preload("res://scripts/level/spike498/spike498.gd")
const Device := preload("res://scripts/device.gd")
const NZ := 64
const FADE := 0.4
const CELL := 8.0
## [family, world spot the tip went into, radius (the piece's reach + 0.1 m), k (sway kept there)]
const ZONES := [
	["mast_flag", Vector3(29.00, 23.60, -54.30), 0.94, 0.20],   # pen 0.67 (round 0) @MeshInstance3D@6004/MastCrown/Spread_mast -> eshInstance3D@5864/MastSpire/Spread_mast
	["mast_flag", Vector3(11.60, 11.30, -56.20), 0.94, 0.20],   # pen 0.47 (round 0) @MeshInstance3D@6006/MastCrown/Spread_mast -> 065/@Node3D@6063/MastGallery/Spread_mast
	["life144", Vector3(96.10, 6.50, -45.30), 0.34, 0.10],   # pen 0.20 (round 0) Docks_dk_net_rack/DocksLook#1 -> taticBody3D@839/@Node3D@837/Spread_docks
	["life144", Vector3(-69.30, 9.10, -40.50), 0.27, 0.10],   # pen 0.17 (round 0) MM_leafy/RoofGardens/Spread_west#185 -> haos_suitcase_mustard/Chaos_scatter_west
	["life144", Vector3(-60.60, 9.10, 3.30), 0.28, 0.10],   # pen 0.17 (round 0) MM_leafy/RoofGardens/Spread_west#115 -> 423/G_greenhouse/RoofGardens/Spread_west
	["life144", Vector3(-76.00, 9.40, -49.30), 0.28, 0.10],   # pen 0.17 (round 0) MM_leafy/RoofGardens/Spread_west#274 -> 856/@Node3D@3842/RoofGardens/Spread_west
	["life144", Vector3(-61.30, 9.10, 3.30), 0.28, 0.10],   # pen 0.17 (round 0) MM_leafy/RoofGardens/Spread_west#114 -> 423/G_greenhouse/RoofGardens/Spread_west
	["life144", Vector3(-50.50, 9.50, -29.60), 0.28, 0.10],   # pen 0.17 (round 0) MM_leafy/RoofGardens/Spread_west#165 -> 537/@Node3D@3523/RoofGardens/Spread_west
	["life144", Vector3(-64.80, 10.20, -56.70), 0.28, 0.10],   # pen 0.16 (round 0) MM_leafy/RoofGardens/Spread_west#314 -> 277/@Node3D@4276/RoofGardens/Spread_west
	["life144", Vector3(-77.20, 10.30, -62.60), 0.28, 0.05],   # pen 0.16 (round 0) MM_leafy/RoofGardens/Spread_west#287 -> e_small/crate_small2/crate_small/Crate32
	["terrace_cloth", Vector3(-74.60, 4.50, 27.30), 0.31, 0.20],   # pen 0.15 (round 0) @MultiMeshInstance3D@8653/MarketTerrace/Spread_wes -> nstance3D@8631/MarketTerrace/Spread_west
	["life144", Vector3(-65.40, 10.30, -67.10), 0.26, 0.05],   # pen 0.15 (round 0) MM_leafy/RoofGardens/Spread_west#335 -> @MultiMeshInstance3D@13445/Look46
	["life144", Vector3(-55.80, 9.50, -21.90), 0.26, 0.05],   # pen 0.15 (round 0) MM_leafy/RoofGardens/Spread_west#147 -> @MeshInstance3D@13940
	["life144", Vector3(-50.90, 9.60, -29.00), 0.28, 0.10],   # pen 0.15 (round 0) MM_leafy/RoofGardens/Spread_west#154 -> @MultiMeshInstance3D@13441/Look46
	["life144", Vector3(-76.60, 10.20, -61.10), 0.26, 0.10],   # pen 0.15 (round 0) MM_leafy/RoofGardens/Spread_west#293 -> hInstance3D@4265/RoofGardens/Spread_west
	["terrace_cloth", Vector3(-59.10, 3.70, 28.00), 0.28, 0.20],   # pen 0.14 (round 0) @MultiMeshInstance3D@10342/MarketBuildUpKit#10 -> nstance3D@8625/MarketTerrace/Spread_west
	["leaf_clump", Vector3(-58.10, 13.60, -67.10), 0.28, 0.20],   # pen 0.14 (round 0) Clumps_3_-2_-3/LeafClumps/RoofGardens/Spread_west# -> 336/@Node3D@4326/RoofGardens/Spread_west
	["terrace_cloth", Vector3(-80.60, 8.60, 8.30), 0.35, 0.32],   # pen 0.14 (round 0) @MultiMeshInstance3D@8653/MarketTerrace/Spread_wes -> nstance3D@8638/MarketTerrace/Spread_west
	["route_pennant", Vector3(1.90, 1.20, -97.00), 0.27, 0.10],   # pen 0.14 (round 0) Route_dish_rt_pennant_b/RoutesLook#6 -> Instance3D@1058/@Node3D@1057/Spread_yard
	["life144", Vector3(-67.30, 10.30, -66.40), 0.27, 0.05],   # pen 0.14 (round 0) MM_leafy/RoofGardens/Spread_west#349 -> 164/@Node3D@4136/RoofGardens/Spread_west
	["life144", Vector3(-72.30, 9.10, -46.20), 0.26, 0.05],   # pen 0.13 (round 0) MM_leafy/RoofGardens/Spread_west#200 -> Chaos_duffel/@Node3D@16666
	["life144", Vector3(-50.10, 9.80, -35.90), 0.24, 0.10],   # pen 0.13 (round 0) MM_petal_ffd133/RoofGardens/Spread_west#33 -> @MeshInstance3D@13918
	["life144", Vector3(-67.70, 10.60, -67.60), 0.28, 0.10],   # pen 0.13 (round 0) MM_petal_ff8c33/RoofGardens/Spread_west#57 -> @MultiMeshInstance3D@13441/Look46
	["life144", Vector3(-50.60, 9.60, -24.30), 0.26, 0.10],   # pen 0.13 (round 0) MM_leafy/RoofGardens/Spread_west#169 -> rch/@Node3D@3507/RoofGardens/Spread_west
	["life144", Vector3(-30.00, 7.70, -35.70), 0.24, 0.05],   # pen 0.13 (round 0) Route_station_rt_flowers_b/RoutesLook#1 -> bel3D@11382/@Node3D@11380/Chaos_cableway
	["life144", Vector3(-55.30, 9.60, -31.70), 0.27, 0.10],   # pen 0.13 (round 0) MM_leafy/RoofGardens/Spread_west#129 -> e_large/crate_large2/crate_large/Crate20
	["life144", Vector3(-55.80, 9.80, -24.50), 0.24, 0.10],   # pen 0.13 (round 0) MM_petal_9e73ff/RoofGardens/Spread_west#13 -> @MeshInstance3D@13932
	["life144", Vector3(-73.00, 9.40, -36.30), 0.26, 0.10],   # pen 0.12 (round 0) MM_leafy/RoofGardens/Spread_west#229 -> @MeshInstance3D@13881
	["life144", Vector3(-67.60, 10.50, -65.40), 0.26, 0.05],   # pen 0.12 (round 0) MM_petal_f280f2/RoofGardens/Spread_west#60 -> 164/@Node3D@4136/RoofGardens/Spread_west
	["life144", Vector3(-62.20, 9.10, 3.70), 0.28, 0.10],   # pen 0.12 (round 0) MM_leafy/RoofGardens/Spread_west#118 -> @MultiMeshInstance3D@13441/Look46
	["life144", Vector3(-50.10, 9.80, -16.20), 0.23, 0.10],   # pen 0.12 (round 0) MM_petal_fff2eb/RoofGardens/Spread_west#46 -> @MeshInstance3D@13918
	["life144", Vector3(-68.60, 10.50, -65.00), 0.22, 0.10],   # pen 0.12 (round 0) MM_petal_f280f2/RoofGardens/Spread_west#59 -> 164/@Node3D@4136/RoofGardens/Spread_west
	["life144", Vector3(-50.20, 9.70, -16.90), 0.22, 0.10],   # pen 0.12 (round 0) MM_petal_f280f2/RoofGardens/Spread_west#15 -> @MeshInstance3D@13919
	["life144", Vector3(4.30, 1.10, 52.50), 0.23, 0.10],   # pen 0.12 (round 0) Route_viaduct_rt_flowers_a/RoutesLook#1 -> Route_viaduct_rt_parapet_post/RoutesLook
	["life144", Vector3(-50.10, 9.80, -26.90), 0.23, 0.10],   # pen 0.12 (round 0) MM_petal_9e73ff/RoofGardens/Spread_west#18 -> @MeshInstance3D@13918
	["life144", Vector3(-55.90, 9.80, -26.90), 0.27, 0.10],   # pen 0.12 (round 0) MM_petal_fff2eb/RoofGardens/Spread_west#30 -> @MeshInstance3D@13932
	["life144", Vector3(-50.20, 9.80, -25.20), 0.22, 0.10],   # pen 0.11 (round 0) MM_petal_ff4d4d/RoofGardens/Spread_west#30 -> @MeshInstance3D@13918
	["life144", Vector3(4.30, 1.10, 65.90), 0.23, 0.10],   # pen 0.11 (round 0) Route_viaduct_rt_flowers_b/RoutesLook#5 -> Route_viaduct_rt_cable_pylon/RoutesLook
	["life144", Vector3(-63.40, 8.50, 4.20), 0.24, 0.10],   # pen 0.11 (round 0) MM_petal_ff4d4d/RoofGardens/Spread_west#25 -> @MeshInstance3D@475/Spread_west
	["life144", Vector3(-50.20, 9.70, -17.50), 0.22, 0.10],   # pen 0.11 (round 0) MM_petal_fff2eb/RoofGardens/Spread_west#50 -> @MeshInstance3D@13919
	["life144", Vector3(-50.20, 9.70, -28.40), 0.24, 0.10],   # pen 0.11 (round 0) MM_petal_ff4d4d/RoofGardens/Spread_west#28 -> @MeshInstance3D@13919
	["life144", Vector3(-76.60, 10.30, -63.50), 0.28, 0.10],   # pen 0.11 (round 0) MM_leafy/RoofGardens/Spread_west#300 -> e_small/crate_small2/crate_small/Crate32
	["life144", Vector3(-80.20, 8.80, -40.00), 0.23, 0.10],   # pen 0.11 (round 0) MM_petal_fff2eb/RoofGardens/Spread_west#82 -> @MeshInstance3D@3631/Spread_west
	["life144", Vector3(-70.00, 7.80, -5.50), 0.23, 0.10],   # pen 0.11 (round 0) MM_dot/RoofGardens/Spread_west#150 -> @MeshInstance3D@466/Spread_west
	["life144", Vector3(-69.40, 10.60, -13.70), 0.23, 0.10],   # pen 0.10 (round 0) MM_petal_ffd133/RoofGardens/Spread_west#27 -> hInstance3D@3454/RoofGardens/Spread_west
	["life144", Vector3(-71.40, 5.90, 3.60), 0.22, 0.10],   # pen 0.10 (round 0) MM_petal_ffd133/RoofGardens/Spread_west#25 -> hInstance3D@3374/RoofGardens/Spread_west
	["terrace_cloth", Vector3(-80.60, 7.50, 11.40), 0.30, 0.38],   # pen 0.10 (round 0) @MultiMeshInstance3D@8653/MarketTerrace/Spread_wes -> nstance3D@8631/MarketTerrace/Spread_west
	["life147", Vector3(6.50, -0.00, 147.50), 0.20, 0.20],   # pen 0.10 (round 0) Life147Tarps -> @MeshInstance3D@57/Spread_junk
	["life144", Vector3(4.30, 1.10, 65.30), 0.23, 0.10],   # pen 0.09 (round 0) Route_viaduct_rt_flowers_b/RoutesLook#5 -> Route_viaduct_rt_cable_pylon/RoutesLook
	["life144", Vector3(-55.90, 9.80, -19.40), 0.23, 0.10],   # pen 0.09 (round 0) MM_petal_fff2eb/RoofGardens/Spread_west#29 -> @MeshInstance3D@13941
	["life144", Vector3(-55.90, 9.80, -30.40), 0.22, 0.10],   # pen 0.09 (round 0) MM_petal_59b3ff/RoofGardens/Spread_west#41 -> @MeshInstance3D@13932
	["life144", Vector3(-92.10, 15.30, -41.90), 0.22, 0.20],   # pen 0.09 (round 0) MM_petal_ff80bf/RoofGardens/Spread_west#8 -> hInstance3D@3961/RoofGardens/Spread_west
	["life144", Vector3(-80.00, 9.70, -64.00), 0.24, 0.10],   # pen 0.09 (round 0) MM_petal_59b3ff/RoofGardens/Spread_west#96 -> @MeshInstance3D@4080/Spread_west
	["life144", Vector3(-69.90, 8.50, -35.80), 0.23, 0.10],   # pen 0.09 (round 0) MM_petal_fff2eb/RoofGardens/Spread_west#81 -> @MeshInstance3D@3630/Spread_west
	["terrace_cloth", Vector3(-108.80, 2.90, 40.30), 0.26, 0.27],   # pen 0.09 (round 0) @MultiMeshInstance3D@10341/MarketBuildUpKit#51 -> nstance3D@8657/MarketTerrace/Spread_west
	["life144", Vector3(-69.00, 9.80, -36.30), 0.23, 0.10],   # pen 0.09 (round 0) MM_petal_ff598c/RoofGardens/Spread_west#25 -> @MeshInstance3D@13876
	["life147", Vector3(-12.10, 1.40, 149.20), 0.19, 0.20],   # pen 0.09 (round 0) Scrap_ball/Spread_junk#39 -> Scrap_pipe/Spread_junk
	["life144", Vector3(-77.20, 10.50, -63.40), 0.23, 0.10],   # pen 0.09 (round 0) MM_petal_f280f2/RoofGardens/Spread_west#52 -> e_small/crate_small2/crate_small/Crate32
	["life147", Vector3(-13.70, 1.20, 149.30), 0.19, 0.20],   # pen 0.09 (round 0) Scrap_ball/Spread_junk#38 -> Scrap_pipe/Spread_junk
	["route_pennant", Vector3(79.30, 2.70, 27.10), 0.27, 0.15],   # pen 0.09 (round 0) Docks_rt_pennant_a/DocksLook#6 -> Docks_dk_lantern/DocksLook
	["life144", Vector3(-50.10, 9.80, -20.80), 0.24, 0.10],   # pen 0.08 (round 0) MM_petal_fff2eb/RoofGardens/Spread_west#53 -> @MeshInstance3D@13918
	["life144", Vector3(-73.60, 13.00, -56.70), 0.24, 0.10],   # pen 0.08 (round 0) MM_petal_9e73ff/RoofGardens/Spread_west#42 -> s/@Label3D@4712/@Node3D@4708/RoofGardens
	["life144", Vector3(-56.00, 8.30, -21.90), 0.23, 0.10],   # pen 0.08 (round 0) MM_dot/RoofGardens/Spread_west#242 -> @MeshInstance3D@480/Spread_west
	["life144", Vector3(-50.20, 9.80, -32.50), 0.23, 0.05],   # pen 0.08 (round 0) MM_petal_ffd133/RoofGardens/Spread_west#35 -> @MeshInstance3D@13918
	["terrace_cloth", Vector3(-74.00, 2.40, 47.20), 0.25, 0.29],   # pen 0.07 (round 0) @MultiMeshInstance3D@8632/MarketTerrace/Spread_wes -> ance3D@18002/Swing/@Node3D@18000/React44
	["life144", Vector3(-60.60, 10.80, -13.60), 0.24, 0.12],   # pen 0.07 (round 0) MM_petal_f280f2/RoofGardens/Spread_west#8 -> hInstance3D@3456/RoofGardens/Spread_west
	["life144", Vector3(-73.80, 9.00, -45.30), 0.26, 0.09],   # pen 0.07 (round 0) MM_leafy/RoofGardens/Spread_west#206 -> Chaos_suitcase_mustard/@Node3D@16666
	["life144", Vector3(-60.60, 12.20, -13.60), 0.24, 0.06],   # pen 0.07 (round 0) MM_petal_59b3ff/RoofGardens/Spread_west#30 -> hInstance3D@3456/RoofGardens/Spread_west
	["life147", Vector3(-13.70, 0.90, 153.00), 0.19, 0.20],   # pen 0.07 (round 0) Scrap_ball/Spread_junk#40 -> Scrap_pipe/Spread_junk
	["life144", Vector3(-75.10, 9.50, -70.00), 0.24, 0.10],   # pen 0.07 (round 0) MM_petal_fff2eb/RoofGardens/Spread_west#104 -> @MeshInstance3D@4080/Spread_west
	["route_pennant", Vector3(58.70, 2.70, 25.30), 0.27, 0.21],   # pen 0.07 (round 0) Docks_rt_pennant_a/DocksLook#0 -> Docks_dk_lantern/DocksLook
	["life147", Vector3(-59.00, 12.10, 20.00), 0.18, 0.20],   # pen 0.07 (round 0) @MultiMeshInstance3D@13322/TerraceLook#23 -> @MultiMeshInstance3D@13341/TerraceLook
	["grass_tuft", Vector3(-68.10, 10.40, -64.70), 0.17, 0.20],   # pen 0.07 (round 0) @MultiMeshInstance3D@17027/GardenGrass#226 -> @MultiMeshInstance3D@13442/Look46
	["life144", Vector3(-50.60, 9.70, -15.00), 0.23, 0.07],   # pen 0.07 (round 0) MM_petal_ff4d4d/RoofGardens/Spread_west#32 -> arch/G_vine_arch/RoofGardens/Spread_west
	["grass_tuft", Vector3(-71.00, 9.10, -45.80), 0.17, 0.20],   # pen 0.07 (round 0) @MultiMeshInstance3D@17026/GardenGrass#235 -> shInstance3D@18596/@Node3D@18595/React44
	["grass_tuft", Vector3(-65.10, 10.40, -62.50), 0.17, 0.20],   # pen 0.07 (round 0) @MultiMeshInstance3D@17027/GardenGrass#412 -> e_small/crate_small2/crate_small/Crate33
	["grass_tuft", Vector3(-71.50, 9.20, -45.30), 0.17, 0.20],   # pen 0.07 (round 0) @MultiMeshInstance3D@17026/GardenGrass#281 -> ance3D@11723/@Node3D@11722/TerracePolish
	["terrace_cloth", Vector3(-75.50, 4.10, 28.60), 0.25, 0.38],   # pen 0.07 (round 0) @MultiMeshInstance3D@8632/MarketTerrace/Spread_wes -> @MultiMeshInstance3D@13461/Look46
	["life147", Vector3(-108.80, 5.80, 18.30), 0.17, 0.20],   # pen 0.07 (round 0) @MultiMeshInstance3D@13452/Look46#0 -> @MultiMeshInstance3D@13445/Look46
	["life147", Vector3(-66.00, 3.80, 28.50), 0.17, 0.20],   # pen 0.06 (round 0) @MultiMeshInstance3D@13322/TerraceLook#31 -> @MeshInstance3D@13314
	["grass_tuft", Vector3(-59.50, 10.30, -61.20), 0.16, 0.20],   # pen 0.06 (round 0) @MultiMeshInstance3D@17027/GardenGrass#1059 -> Chaos_rubble/@Node3D@16666
	["life147", Vector3(-12.10, 1.30, 153.00), 0.19, 0.20],   # pen 0.06 (round 0) Scrap_ball/Spread_junk#41 -> Scrap_pipe/Spread_junk
	["grass_tuft", Vector3(-63.10, 9.10, -46.80), 0.17, 0.20],   # pen 0.06 (round 0) @MultiMeshInstance3D@17026/GardenGrass#1105 -> @MultiMeshInstance3D@13441/Look46
	["terrace_cloth", Vector3(-102.60, 2.50, 11.50), 0.16, 0.05],   # pen 0.06 (round 0) @MultiMeshInstance3D@8622/MarketTerrace/Spread_wes -> nstance3D@8618/MarketTerrace/Spread_west
	["grass_tuft", Vector3(-57.70, 10.30, -68.50), 0.17, 0.20],   # pen 0.06 (round 0) @MultiMeshInstance3D@17027/GardenGrass#2615 -> @MultiMeshInstance3D@13442/Look46
	["terrace_cloth", Vector3(-110.50, -1.20, 47.80), 0.17, 0.20],   # pen 0.06 (round 0) @MultiMeshInstance3D@8622/MarketTerrace/Spread_wes -> nstance3D@8616/MarketTerrace/Spread_west
	["terrace_cloth", Vector3(-124.30, 7.00, 20.60), 0.16, 0.05],   # pen 0.06 (round 0) @MultiMeshInstance3D@8622/MarketTerrace/Spread_wes -> nstance3D@8616/MarketTerrace/Spread_west
	["terrace_cloth", Vector3(-110.50, 1.70, 25.80), 0.16, 0.20],   # pen 0.06 (round 0) @MultiMeshInstance3D@8622/MarketTerrace/Spread_wes -> nstance3D@8618/MarketTerrace/Spread_west
	["grass_tuft", Vector3(-74.50, 9.20, -42.20), 0.16, 0.20],   # pen 0.06 (round 0) @MultiMeshInstance3D@17026/GardenGrass#185 -> Chaos_suitcase_teal/Chaos_scatter_west
	["leaf_clump", Vector3(-86.70, 10.10, -42.10), 0.16, 0.20],   # pen 0.06 (round 0) Clumps_1_-3_-2/LeafClumps/RoofGardens/Spread_west# -> hInstance3D@3906/RoofGardens/Spread_west
	["grass_tuft", Vector3(-68.20, 10.30, -61.30), 0.16, 0.05],   # pen 0.06 (round 0) @MultiMeshInstance3D@17027/GardenGrass#1944 -> @MultiMeshInstance3D@13441/Look46
	["life144", Vector3(-50.20, 9.70, -18.30), 0.23, 0.08],   # pen 0.06 (round 0) MM_petal_ffd133/RoofGardens/Spread_west#39 -> @MeshInstance3D@13919
	["grass_tuft", Vector3(-51.50, 9.10, -11.40), 0.16, 0.20],   # pen 0.06 (round 0) @MultiMeshInstance3D@17024/GardenGrass#183 -> shInstance3D@18450/@Node3D@18449/React73
	["grass_tuft", Vector3(-60.50, 9.20, -3.30), 0.17, 0.20],   # pen 0.05 (round 0) @MultiMeshInstance3D@17023/GardenGrass#35 -> Chaos_suitcase_teal/Chaos_scatter_west
	["leaf_clump", Vector3(-70.10, 11.10, -38.80), 0.15, 0.20],   # pen 0.05 (round 0) Clumps_1_-2_-2/LeafClumps/RoofGardens/Spread_west# -> 691/@Node3D@3690/RoofGardens/Spread_west
	["grass_tuft", Vector3(-61.70, 9.10, -3.60), 0.16, 0.20],   # pen 0.05 (round 0) @MultiMeshInstance3D@17023/GardenGrass#258 -> Chaos_duffel/@Node3D@16666
	["life144", Vector3(-71.80, 9.20, -46.60), 0.22, 0.08],   # pen 0.05 (round 0) MM_petal_fff2eb/RoofGardens/Spread_west#59 -> shInstance3D@18594/@Node3D@18593/React44
	["terrace_cloth", Vector3(-92.00, -2.80, 54.60), 0.16, 0.20],   # pen 0.05 (round 0) @MultiMeshInstance3D@8622/MarketTerrace/Spread_wes -> nstance3D@8617/MarketTerrace/Spread_west
	["grass_tuft", Vector3(-70.50, 9.10, -45.10), 0.17, 0.20],   # pen 0.05 (round 0) @MultiMeshInstance3D@17026/GardenGrass#35 -> shInstance3D@18596/@Node3D@18595/React44
	["grass_tuft", Vector3(-69.40, 9.10, -41.20), 0.16, 0.20],   # pen 0.05 (round 0) @MultiMeshInstance3D@17026/GardenGrass#114 -> haos_suitcase_mustard/Chaos_scatter_west
	["grass_tuft", Vector3(-72.90, 7.00, 1.70), 0.16, 0.20],   # pen 0.05 (round 0) @MultiMeshInstance3D@17025/GardenGrass#17 -> e_large/crate_large2/crate_large/Crate29
	["leaf_clump", Vector3(-61.20, 9.60, 3.30), 0.15, 0.20],   # pen 0.05 (round 0) Clumps_1_-2_0/LeafClumps/RoofGardens/Spread_west#1 -> 423/G_greenhouse/RoofGardens/Spread_west
	["terrace_cloth", Vector3(-75.40, 3.00, 27.30), 0.15, 0.20],   # pen 0.05 (round 0) @MultiMeshInstance3D@13338/TerraceLook#12 -> nstance3D@8651/MarketTerrace/Spread_west
	["terrace_cloth", Vector3(-95.10, 1.10, 11.50), 0.16, 0.20],   # pen 0.05 (round 0) @MultiMeshInstance3D@8622/MarketTerrace/Spread_wes -> nstance3D@8616/MarketTerrace/Spread_west
	["grass_tuft", Vector3(-66.70, 9.10, -40.30), 0.16, 0.20],   # pen 0.05 (round 0) @MultiMeshInstance3D@17026/GardenGrass#298 -> shInstance3D@18606/@Node3D@18605/React44
	["route_pennant", Vector3(38.20, 3.00, -47.00), 0.27, 0.27],   # pen 0.05 (round 0) Route_barge_rt_pennant_a/RoutesLook#4 -> (freed)
	["terrace_cloth", Vector3(-86.00, 3.00, 9.60), 0.17, 0.20],   # pen 0.05 (round 0) @MultiMeshInstance3D@8622/MarketTerrace/Spread_wes -> nstance3D@8617/MarketTerrace/Spread_west
	["grass_tuft", Vector3(-64.80, 9.20, -38.60), 0.15, 0.20],   # pen 0.05 (round 0) @MultiMeshInstance3D@17026/GardenGrass#976 -> shInstance3D@18527/@Node3D@18525/React73
	["garden_foliage", Vector3(-65.80, 9.60, -49.70), 0.25, 0.49],   # pen 0.05 (round 0) MM_leafbox/RoofGardens/Spread_west#4 -> @MeshInstance3D@13899
	["life144", Vector3(-55.80, 9.80, -22.70), 0.22, 0.10],   # pen 0.05 (round 0) MM_petal_fff2eb/RoofGardens/Spread_west#28 -> @MeshInstance3D@13932
	["life144", Vector3(-70.00, 7.80, 2.60), 0.23, 0.10],   # pen 0.04 (round 0) MM_petal_59b3ff/RoofGardens/Spread_west#32 -> @MeshInstance3D@466/Spread_west
	["terrace_cloth", Vector3(-86.40, 0.70, 13.50), 0.16, 0.20],   # pen 0.04 (round 0) @MultiMeshInstance3D@8622/MarketTerrace/Spread_wes -> nstance3D@8618/MarketTerrace/Spread_west
	["terrace_cloth", Vector3(-80.50, 1.00, 13.50), 0.16, 0.20],   # pen 0.04 (round 0) @MultiMeshInstance3D@8622/MarketTerrace/Spread_wes -> nstance3D@8617/MarketTerrace/Spread_west
	["grass_tuft", Vector3(-58.20, 9.10, -7.00), 0.15, 0.20],   # pen 0.04 (round 0) @MultiMeshInstance3D@17023/GardenGrass#446 -> Chaos_duffel/Chaos_scatter_west
	["grass_tuft", Vector3(-55.10, 9.20, -7.80), 0.16, 0.20],   # pen 0.04 (round 0) @MultiMeshInstance3D@17024/GardenGrass#157 -> shInstance3D@18465/@Node3D@18464/React44
	["route_pennant", Vector3(79.30, 2.70, 32.90), 0.27, 0.28],   # pen 0.04 (round 0) Docks_rt_pennant_b/DocksLook#9 -> Docks_dk_lantern/DocksLook
	["grass_tuft", Vector3(-58.10, 9.10, -3.60), 0.17, 0.20],   # pen 0.04 (round 0) @MultiMeshInstance3D@17023/GardenGrass#31 -> shInstance3D@18463/@Node3D@18462/React44
	["grass_tuft", Vector3(-68.60, 9.20, -40.90), 0.15, 0.20],   # pen 0.04 (round 0) @MultiMeshInstance3D@17026/GardenGrass#911 -> shInstance3D@18588/@Node3D@18587/React44
	["grass_tuft", Vector3(-73.90, 9.10, -44.90), 0.15, 0.20],   # pen 0.04 (round 0) @MultiMeshInstance3D@17026/GardenGrass#1006 -> shInstance3D@18584/@Node3D@18583/React44
	["terrace_cloth", Vector3(-128.50, 5.40, 14.50), 0.16, 0.20],   # pen 0.04 (round 0) @MultiMeshInstance3D@8622/MarketTerrace/Spread_wes -> nstance3D@8616/MarketTerrace/Spread_west
	["mast_flag", Vector3(27.10, 29.20, -54.20), 0.94, 0.48],   # pen 0.41 (round 1) @MeshInstance3D@6004/MastCrown/Spread_mast -> @MultiMeshInstance3D@6480/Spread_mast
	["mast_flag", Vector3(24.30, 26.10, -54.40), 0.94, 0.58],   # pen 0.32 (round 1) @MeshInstance3D@6006/MastCrown/Spread_mast -> Batch351/StaticBatches
	["terrace_cloth", Vector3(-74.80, 5.10, 27.20), 0.31, 0.23],   # pen 0.14 (round 1) @MultiMeshInstance3D@8653/MarketTerrace/Spread_wes -> @MultiMeshInstance3D@13461/Look46
	["life147", Vector3(6.20, -0.00, 153.30), 0.21, 0.20],   # pen 0.11 (round 1) Life147Tarps -> @MeshInstance3D@57/Spread_junk
	["terrace_cloth", Vector3(-80.60, 8.60, 9.70), 0.35, 0.65],   # pen 0.06 (round 1) @MultiMeshInstance3D@8653/MarketTerrace/Spread_wes -> nstance3D@8631/MarketTerrace/Spread_west
	["life144", Vector3(-67.00, 10.60, -65.20), 0.22, 0.20],   # pen 0.12 (round 2) MM_petal_f280f2/RoofGardens/Spread_west#60 -> @MultiMeshInstance3D@13441/Look46
	["life147", Vector3(4.20, -0.00, 152.30), 0.21, 0.20],   # pen 0.11 (round 2) Life147Tarps -> @MeshInstance3D@57/Spread_junk
	["life144", Vector3(-55.80, 9.80, -27.50), 0.23, 0.20],   # pen 0.09 (round 2) MM_petal_59b3ff/RoofGardens/Spread_west#34 -> Batch560/StaticBatches
	["life144", Vector3(-67.40, 10.40, -67.10), 0.23, 0.20],   # pen 0.07 (round 2) MM_petal_59b3ff/RoofGardens/Spread_west#86 -> @MultiMeshInstance3D@13441/Look46
]
const SIG := {
	"life144": ["global uniform float wind_gust;", "float w = vcol.a;"],
	"life147": ["vec3 P = vec3(", "uniform float hang"],
	"leaf_clump": ["float outer = info.x;"],
	"grass_tuft": ["uniform float wind = 0.09;"],
	"garden_foliage": ["float up = clamp(VERTEX.y + 0.6, 0.0, 1.6);"],
	"terrace_cloth": ["float k = clamp(-VERTEX.y * 1.4 + 0.15, 0.0, 1.0);"],
	"route_pennant": ["uniform float mode = 0.0;   // 0: hangs"],
	"mast_flag": ["uniform vec3 wind = vec3(0.0, 0.0, 1.0);"],
}
const HEAD := """
uniform vec4 s300_z[64];
uniform float s300_k[64];
float s300_f(vec3 p) {
	float f = 1.0;
	for (int i = 0; i < 64; i++) {
		if (s300_z[i].w > 0.0) f = min(f, mix(s300_k[i], 1.0, smoothstep(s300_z[i].w, s300_z[i].w + 0.4, distance(p, s300_z[i].xyz))));
	}
	return f;
}
"""

var L: Node
var _frames := 0
var _grid := {}            # Vector3i -> [zone index]
var _todo: Array = []      # instance ids still to look at
var _walked := false
var _shaders := {}         # source Shader -> damped copy
var fixed: Array = []      # { node, surf (-1: override), was: Material, now: Material, zones }
var log_on := OS.get_cmdline_user_args().has("--sway300-log")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-sway300") and not Device.phone()

func _ready() -> void:
	L = get_parent()
	process_priority = 210
	for i in ZONES.size():
		var c: Vector3 = ZONES[i][1]
		var k := Vector3i((c / CELL).floor())
		if not _grid.has(k): _grid[k] = []
		_grid[k].append(i)

var _walk: S498.Walk = null
func _physics_process(_dt: float) -> void:
	_frames += 1
	if _todo.is_empty():
		if _frames < 150: return   # wind225 has patched its shaders by frame 90
		var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
		if b != null and "done" in b and not b.done and _frames < 14400: return   # the batcher merges the dressing first
		if not _walked:
			if S498.ON:      # spike498: the search a slice a frame
				if _walk == null: _walk = S498.Walk.new(L, "GeometryInstance3D")
				if not _walk.step(): return
				for g in _walk.out: if is_instance_valid(g): _todo.append(g.get_instance_id())
				_walk = null
			else:
				for g in L.find_children("*", "GeometryInstance3D", true, false): _todo.append(g.get_instance_id())
			_walked = true
		else:
			set_physics_process(false); return
	var budget := 500
	var until := Time.get_ticks_usec() + S498.SLICE_US
	while budget > 0 and not _todo.is_empty():
		budget -= 1
		var g := instance_from_id(_todo.pop_back()) as GeometryInstance3D
		if g and g.is_inside_tree() and g.visible: _try(g)
		if S498.ON and Time.get_ticks_usec() >= until: break      # spike498: not 500 whatever they cost
	if _todo.is_empty():
		if log_on: print("[sway300] damped %d pieces with %d shader copies" % [fixed.size(), _shaders.size()])
		set_physics_process(false)

func _try(g: GeometryInstance3D) -> void:
	if not (g is MeshInstance3D or g is MultiMeshInstance3D): return
	var ab := g.global_transform * g.get_aabb()
	if ab.size.length() < 0.05: return
	var near := _zones_in(ab.grow(1.5))
	if near.is_empty(): return
	if g is MeshInstance3D:
		var mi := g as MeshInstance3D
		if mi.mesh == null: return
		if mi.material_override: return _swap(g, -1, mi.material_override, near)
		for s in mi.mesh.get_surface_count():
			var m: Material = mi.get_surface_override_material(s)
			if m == null: m = mi.mesh.surface_get_material(s)
			_swap(g, s, m, near)
	else:
		var mmi := g as MultiMeshInstance3D
		if mmi.material_override: return _swap(g, -1, mmi.material_override, near)
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null: return
		if mm.mesh.get_surface_count() == 1: return _swap(g, -1, mm.mesh.surface_get_material(0), near)
		for s in mm.mesh.get_surface_count():   # a merged kit prop (pole + flag): this multimesh gets its own copy of the mesh
			_swap(g, s, mm.mesh.surface_get_material(s), near)

func _zones_in(ab: AABB) -> Array:
	var out: Array = []
	var a := Vector3i((ab.position / CELL).floor()); var b := Vector3i((ab.end / CELL).floor())
	if (b - a).x * (b - a).y * (b - a).z > 400: return out
	if S498.ON and ((b - a).x + 1) * ((b - a).y + 1) * ((b - a).z + 1) > _grid.size():      # spike498: a wide flat piece (the sky world's 91 ms one): the zones' own cells instead, in the same order
		var ks: Array = _grid.keys().filter(func(k: Vector3i): return k.x >= a.x and k.x <= b.x and k.y >= a.y and k.y <= b.y and k.z >= a.z and k.z <= b.z)
		ks.sort()
		for k in ks:
			for i in _grid[k]: if ab.has_point(ZONES[i][1]): out.append(i)
		return out
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				for i in _grid.get(Vector3i(x, y, z), []):
					if ab.has_point(ZONES[i][1]): out.append(i)
	return out

static func family(m: Material) -> String:
	if not (m is ShaderMaterial) or (m as ShaderMaterial).shader == null: return ""
	var c := (m as ShaderMaterial).shader.code
	for f in SIG:
		var ok := true
		for t in SIG[f]: if not c.contains(t): ok = false; break
		if ok: return f
	return ""

func _swap(g: GeometryInstance3D, surf: int, m: Material, near: Array) -> void:
	var fam := family(m)
	if fam == "": return
	var mine: Array = []
	for i in near: if ZONES[i][0] == fam: mine.append(i)
	if mine.is_empty(): return
	var sh := _damped((m as ShaderMaterial).shader)
	if sh == null: return
	mine.sort_custom(func(a, b): return ZONES[a][3] < ZONES[b][3])   # the strongest trims first if there are too many
	var zs := PackedVector4Array(); var ks := PackedFloat32Array()
	for j in NZ:
		if j < mine.size():
			var z: Array = ZONES[mine[j]]
			var c: Vector3 = z[1]
			zs.append(Vector4(c.x, c.y, c.z, z[2])); ks.append(z[3])
		else:
			zs.append(Vector4.ZERO); ks.append(1.0)
	var src := m as ShaderMaterial
	var c := src.duplicate() as ShaderMaterial
	c.shader = sh
	for u in src.shader.get_shader_uniform_list():
		c.set_shader_parameter(u.name, src.get_shader_parameter(u.name))
	c.set_shader_parameter("s300_z", zs); c.set_shader_parameter("s300_k", ks)
	if surf < 0: g.material_override = c
	elif g is MeshInstance3D: (g as MeshInstance3D).set_surface_override_material(surf, c)
	else:
		var mm := (g as MultiMeshInstance3D).multimesh
		if not mm.has_meta("s300_own"):
			mm.mesh = mm.mesh.duplicate(); mm.set_meta("s300_own", true)
		mm.mesh.surface_set_material(surf, c)
	if fam == "mast_flag":   # mast_fx drives the gust on every flag material it knows
		var fx: Node = L.get_node_or_null("MastFX")
		if fx and "flag_mats" in fx and (fx.flag_mats as Array).has(src): fx.flag_mats.append(c)
	fixed.append({ node = g, surf = surf, src = src, now = c, zones = mine.slice(0, NZ) })
	if log_on: print("[sway300] %s %s: %d zones" % [fam, g.get_path(), mini(mine.size(), NZ)])

## a copy of the shader whose vertex offset is scaled by s300_f() at the vertex's rest point in the world
func _damped(src: Shader) -> Shader:
	if _shaders.has(src): return _shaders[src]
	var code := src.code
	var sh: Shader = null
	var vt := code.find("void vertex() {")
	if vt >= 0 and not code.contains("s300_f"):
		var open := vt + "void vertex() {".length()
		var depth := 1; var i := open
		while i < code.length() and depth > 0:
			var ch := code[i]
			if ch == "{": depth += 1
			elif ch == "}": depth -= 1
			i += 1
		var body := code.substr(open, i - 1 - open)
		if depth == 0 and not body.contains("return"):
			code = code.substr(0, vt) + HEAD + code.substr(vt, open - vt) \
				+ "\n\tvec3 s300_rest = VERTEX;\n\tfloat s300_d = s300_f((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);" + body \
				+ "\n\tVERTEX = s300_rest + (VERTEX - s300_rest) * s300_d;\n}" + code.substr(i)
			sh = Shader.new(); sh.code = code
	_shaders[src] = sh
	return sh
