extends SceneTree
## Does the engine count a copy's own scale when it picks a far version? (dev only) A board whose far version is its left half: a copy at x10 in
## a node at x1, then the other way round. Forward+, 4.7.2: the copy changes over between 13 and 16 m, the node between 135 and 150 m, so it does not.
## `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 -s res://scripts/level/o740/o740_check.gd`
func _initialize():
	var a=[];a.resize(Mesh.ARRAY_MAX)
	a[0]=PackedVector3Array([Vector3(-1,-1,0),Vector3(-1,1,0),Vector3(0,1,0),Vector3(0,-1,0),Vector3(0,-1,0),Vector3(0,1,0),Vector3(1,1,0),Vector3(1,-1,0)])
	a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3,4,5,6,4,6,7])
	var m=ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{0.02:PackedInt32Array([0,1,2,0,2,3])})
	var mat=StandardMaterial3D.new();mat.shading_mode=0;mat.cull_mode=2;m.surface_set_material(0,mat)
	var w=Node3D.new(); root.add_child(w)
	var cam=Camera3D.new(); cam.fov=75; cam.far=4000; w.add_child(cam); cam.current=true
	for k in 2:
		var mm=MultiMesh.new();mm.transform_format=1;mm.mesh=m;mm.instance_count=1
		mm.set_instance_transform(0,Transform3D(Basis().scaled(Vector3.ONE*(10.0 if k==0 else 1.0)),Vector3.ZERO))
		var g=MultiMeshInstance3D.new();g.multimesh=mm;w.add_child(g);g.scale=Vector3.ONE*(1.0 if k==0 else 10.0)
		for d in [10.0,13.0,16.0,20.0,60.0,120.0,135.0,150.0,200.0]:
			g.position=Vector3(0,0,-d)
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			var im=root.get_texture().get_image(); var h=im.get_height()/2; var c=im.get_width()/2
			var o=maxi(1,int(3.0/d*im.get_height()/1.53))
			print("copy x10" if k==0 else "node x10"," d ",d," full ",im.get_pixel(c+o,h).r>0.8, " left ",im.get_pixel(c-o,h).r>0.8)
		g.visible=false
	quit()
