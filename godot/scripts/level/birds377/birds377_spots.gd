extends RefCounted
## birds377 perches, picked by tools/pick_spots.py from birds377_scan.gd's list (drawn and solid tops with an edge,
## clear over them, no crates or barrels). NEW: [position, yaw] of the new gulls; SPARE: free perches for flights.
const NEW := [
	[Vector3(61.50, 3.000, 43.50), -3.14],   # docks
	[Vector3(62.50, 3.000, 43.50), -3.14],   # docks
	[Vector3(63.50, 3.000, 43.50), -1.57],   # docks
	[Vector3(86.50, 2.400, 45.50), -0.00],   # docks
	[Vector3(87.50, 2.400, 45.50), -0.00],   # docks
	[Vector3(86.50, 2.400, 47.50), -3.14],   # docks
	[Vector3(88.50, 4.506, 14.50), -3.14],   # docks
	[Vector3(89.50, 4.506, 14.50), -3.14],   # docks
	[Vector3(90.50, 4.506, 14.50), -3.14],   # docks
	[Vector3(25.50, 10.400, -48.50), 1.57],   # mast
	[Vector3(25.50, 10.400, -47.50), 1.57],   # mast
	[Vector3(27.50, 10.400, -48.50), -1.57],   # mast
	[Vector3(-57.50, 4.800, -130.50), 1.57],   # yard
	[Vector3(-57.50, 4.800, -129.50), 1.57],   # yard
	[Vector3(-55.50, 4.800, -130.50), -1.57],   # yard
	[Vector3(-57.50, 4.800, -115.50), 1.57],   # yard
	[Vector3(-57.50, 4.800, -116.50), 1.57],   # yard
	[Vector3(-57.50, 4.800, -114.50), 1.57],   # yard
]
const SPARE := [
	Vector3(63.50, 2.500, 21.50),   # docks
	Vector3(166.50, 1.300, 19.50),   # docks
	Vector3(104.50, 7.130, -40.50),   # docks
	Vector3(114.50, 9.000, 43.50),   # docks
	Vector3(144.50, 3.006, 41.50),   # docks
	Vector3(94.50, 5.300, -12.50),   # docks
	Vector3(92.50, 1.300, 23.50),   # docks
	Vector3(90.50, 2.400, 47.50),   # docks
	Vector3(65.50, 5.000, 38.50),   # docks
	Vector3(105.50, 2.400, 32.50),   # docks
	Vector3(76.50, 1.500, 23.50),   # docks
	Vector3(122.50, 1.200, 40.50),   # docks
	Vector3(97.50, 4.800, 41.50),   # docks
	Vector3(91.50, 2.400, 16.50),   # docks
	Vector3(141.50, 9.000, 43.50),   # docks
	Vector3(103.50, 4.800, 26.50),   # docks
	Vector3(97.50, 2.400, 47.50),   # docks
	Vector3(104.50, 1.300, 38.50),   # docks
	Vector3(-75.50, 7.204, -23.50),   # gardens
	Vector3(-67.50, 14.000, -65.50),   # gardens
	Vector3(-77.50, 11.200, -60.50),   # gardens
	Vector3(-71.50, 11.800, -15.50),   # gardens
	Vector3(-16.50, 3.600, 114.50),   # junkyard
	Vector3(38.50, 1.200, 139.50),   # junkyard
	Vector3(-46.50, 3.600, 86.50),   # junkyard
	Vector3(-37.50, 1.000, 141.50),   # junkyard
	Vector3(-3.50, 2.600, 84.50),   # junkyard
	Vector3(7.50, 1.000, 142.50),   # junkyard
	Vector3(11.50, 1.300, 104.50),   # junkyard
	Vector3(-16.50, 2.400, 137.50),   # junkyard
	Vector3(-25.50, 3.600, 86.50),   # junkyard
	Vector3(6.50, 0.950, 122.50),   # junkyard
	Vector3(-43.50, 7.200, 125.50),   # junkyard
	Vector3(41.50, 4.800, 123.50),   # junkyard
	Vector3(15.50, 2.400, 152.50),   # junkyard
	Vector3(15.50, 1.300, 130.50),   # junkyard
	Vector3(-26.50, 1.300, 118.50),   # junkyard
	Vector3(-36.50, 3.600, 86.50),   # junkyard
	Vector3(37.50, 3.400, 129.50),   # junkyard
	Vector3(9.50, 1.900, 128.50),   # junkyard
	Vector3(17.50, 9.000, -56.50),   # mast
	Vector3(53.00, 23.000, -63.50),   # mast
	Vector3(36.50, 12.800, -42.50),   # mast
	Vector3(18.50, 17.600, -41.50),   # mast
	Vector3(30.50, 4.600, -52.50),   # mast
	Vector3(44.00, 14.600, -61.50),   # mast
	Vector3(27.50, 12.800, -44.50),   # mast
	Vector3(31.50, 6.100, -46.50),   # mast
	Vector3(31.50, 12.800, -42.50),   # mast
	Vector3(49.00, 23.000, -63.50),   # mast
	Vector3(-21.50, 7.500, 20.50),   # plaza
	Vector3(-9.50, 3.120, -35.50),   # plaza
	Vector3(21.50, 5.000, 36.50),   # plaza
	Vector3(5.50, 2.620, 15.50),   # plaza
	Vector3(-10.50, 5.000, 43.50),   # plaza
	Vector3(19.50, 12.200, 20.50),   # plaza
	Vector3(10.50, 5.000, 45.50),   # plaza
	Vector3(8.50, 7.400, 28.50),   # plaza
	Vector3(-18.50, 5.000, 37.50),   # plaza
	Vector3(-16.50, 2.500, 27.50),   # plaza
	Vector3(12.50, 1.200, 35.50),   # plaza
	Vector3(19.50, 5.000, 27.50),   # plaza
	Vector3(10.50, 9.800, 20.50),   # plaza
	Vector3(13.50, 1.200, 16.50),   # plaza
	Vector3(14.50, 12.200, 24.50),   # plaza
	Vector3(-17.50, 5.000, 43.50),   # plaza
	Vector3(-16.50, 2.500, 21.50),   # plaza
	Vector3(19.50, 5.000, 32.50),   # plaza
	Vector3(-73.50, 3.204, 47.50),   # terrace
	Vector3(-107.50, 3.204, 51.50),   # terrace
	Vector3(-65.50, 2.600, 25.50),   # terrace
	Vector3(-61.50, 3.204, 47.50),   # terrace
	Vector3(-100.50, 3.204, 51.50),   # terrace
	Vector3(-67.50, 3.204, 47.50),   # terrace
	Vector3(-2.50, 3.120, -72.50),   # yard
	Vector3(-57.50, 7.200, -127.50),   # yard
	Vector3(51.50, 3.120, -111.50),   # yard
	Vector3(-10.50, 1.200, -8.50),   # yard
	Vector3(-30.50, 11.000, -108.50),   # yard
	Vector3(14.50, 2.400, -100.50),   # yard
	Vector3(-30.50, 11.000, -139.50),   # yard
	Vector3(30.50, 2.200, -124.50),   # yard
	Vector3(-52.50, 1.200, -104.50),   # yard
	Vector3(-14.50, 4.800, -98.50),   # yard
	Vector3(-36.50, 1.100, -124.50),   # yard
	Vector3(3.50, 2.660, -11.50),   # yard
	Vector3(29.50, 5.300, -114.50),   # yard
	Vector3(-31.50, 1.200, -115.50),   # yard
	Vector3(-41.50, 1.100, -115.50),   # yard
	Vector3(-39.50, 4.800, -132.50),   # yard
	Vector3(-54.50, 3.000, -120.50),   # yard
	Vector3(-57.50, 2.400, -111.50),   # yard
]
