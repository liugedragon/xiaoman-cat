extends RefCounted
const PATHS={
"sparkle":"M10 3Q10 12 2 12Q10 12 10 21Q10 12 18 12Q10 12 10 3ZM19 2v6M16 5h6M18 16v5M15.5 18.5h5",
"window":"M3 4h18v15H3ZM12 4v5M2 21h20M7 16c1-6 8-3 8-7 1 2 1 5-1 6s-4 0-7 1ZM15 10l3 1-2 1M10 16l-1 3",
"knead":"M3 21Q2 16 8 14L8 9Q8 4 12 4T16 9V14Q22 16 21 21ZM12 5v6M3 13V9q0-3 4-2m14 6V9q0-3-4-2M8 16v2m8-2v2",
"feather":"M3 21 16 8M7 17C4 11 13 3 21 3 21 10 18 15 14 16L13 13 11 18Z",
"rain":"M6 15H5A4 4 0 1 1 6 7 6 6 0 0 1 18 8 3.5 3.5 0 0 1 19 15H17M9 13l-2 5m6-4-3 7m6-5-2 5",
"cat":"M3 11V3L9 6Q12 5 15 6L21 3V11C24 24 0 24 3 11ZM7 12h1m8 0h1m-7 3q2 2 4 0M1 14l5 1m12 0 5-1",
"call":"M3 9v6h5l6 4V5L8 9ZM17 9q3 3 0 6m3-9q5 6 0 12",
"pet":"M12 21 3 12C-3 5 7-1 12 6 17-1 27 5 21 12ZM8 7q-3-1-3 2",
"play":"M22 12A10 10 0 1 1 2 12a10 10 0 0 1 20 0ZM3 7q7 2 9 8M7 3q1 4 6 7M19 5Q9 10 7 20M21 10Q14 13 12 22M21 15q-3 2-4 5",
"feed":"M2 12h20l-3 8H5ZM5 11a3 3 0 0 1 3-4q3-6 7-1 5-1 5 6M10 9h.01m5-1h.01",
"water":"M12 2C10 6 4 10 4 15a8 8 0 0 0 16 0C20 10 14 6 12 2ZM8 14q-1 3 2 4",
"sand":"M2 11h20l-2 9H4ZM5 11q7-6 14 0M8 5h.01M14 3h.01M18 6h.01",
"head":"M4 3h16v12l-6 6H4ZM14 21v-6h6M8 8v1m7-1v1m-6 3q3 2 5 0",
"back":"M3 10V4h18v6M12 8v6m-3-3 3 3 3-3M3 20q1-5 6-3h7q4 0 5 3M4 19l-2-3",
"pause":"M8 5v14M16 5v14","run":"M6 4v16l14-8Z",
"lens":"M4 9a8 8 0 1 1 0 7M4 4v6h6M3 9l1 1",
"settings":"M3 6h5m4 0h9M3 12h10m4 0h4M3 18h3m4 0h11M12 6a2 2 0 1 1-4 0 2 2 0 1 1 4 0Zm5 6a2 2 0 1 1-4 0 2 2 0 1 1 4 0ZM10 18a2 2 0 1 1-4 0 2 2 0 1 1 4 0Z",
"camera":"M2 8q0-2 2-2h3l2-3h6l2 3h3q2 0 2 2v10q0 2-2 2H4q-2 0-2-2ZM16.5 13a4.5 4.5 0 1 1-9 0 4.5 4.5 0 1 1 9 0Z",
"rest":"M20 15A9 9 0 0 1 9 3a9 9 0 1 0 11 12ZM16 3v6M13 6h6",
"box":"M3 7 12 3 21 7V17L12 21 3 17ZM3 7l9 4 9-4M12 11v10M7 5l9 4",
"book":"M3 3q6-1 9 2 3-3 9-2v16q-6-1-9 2-3-3-9-2ZM12 5v16",
"sun":"M17 12a5 5 0 1 1-10 0 5 5 0 1 1 10 0ZM12 1v3m0 16v3M1 12h3m16 0h3M4 4l2 2m12 12 2 2M4 20l2-2M18 6l2-2",
"close":"M5 5l14 14M19 5 5 19","save":"M12 3v12m-5-5 5 5 5-5M3 14v6h18v-6",
"expand":"M3 9V3h6M3 15v6h6M21 9V3h-6M21 15v6h-6",
"watch":"M4 4h16v16H4ZM12 4v16M4 12h16",
"hide":"M2 12Q12-2 22 12 12 26 2 12ZM15 12a3 3 0 1 1-6 0 3 3 0 1 1 6 0Z"
}
var cache={}
func get_texture(key:String):
	if cache.has(key):return cache[key]
	var im=Image.new()
	var svg='<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="%s" stroke="white" stroke-width="1.57" stroke-linejoin="round" stroke-linecap="round" fill="none"/></svg>'%PATHS.get(key,PATHS.cat)
	im.load_svg_from_string(svg,3.)
	im.generate_mipmaps()
	cache[key]=ImageTexture.create_from_image(im)
	return cache[key]
