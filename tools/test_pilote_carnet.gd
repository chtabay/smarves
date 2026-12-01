extends SceneTree
## Le carnet ouvert par-dessus le bureau du club (remontée R-031, 29/11) : seuls ses boutons se voient.
## godot --headless --path . -s tools/test_pilote_carnet.gd
## Ceux du bureau, dessous, ne sont plus dans la liste : un clic par numéro allait à l'un d'eux, et tombait
## sur le carnet à sa place (un autre message, puis « Mes clubs »). Et le clic aux coordonnées (R-032).

const TMP := "user://test_pilote_carnet/"

var fails := 0
var P: Node


func check(ok: bool, what: String) -> void:
	print(("ok      " if ok else "ÉCHEC   ") + what)
	if not ok:
		fails += 1


func bouton(v: Dictionary, texte: String) -> Dictionary:
	for b in v.get("boutons", []):
		if str(b.texte) == texte or str(b.texte).begins_with(texte):
			return b
	return {}


func _initialize() -> void:
	_lancer.call_deferred()


func _lancer() -> void:
	create_timer(200.0).timeout.connect(func():
		print("ÉCHEC   trop long : l'essai s'arrête")
		quit(1))
	P = root.get_node("Pilote")
	var foot: Node = root.get_node("Football")
	var m: Node = root.get_node("Mercato")
	DirAccess.make_dir_recursive_absolute(TMP)
	foot.dossier = TMP
	m.dossier = TMP
	foot.effacer()
	m.effacer()
	var t: int = foot.coup_envoi(1, 3) + 3 * 86400 + 6 * 3600
	foot.regler_horloge(func(): return t)
	load("res://tools/essai.gd").greffer(root)
	foot.actualiser()
	var club := "smarves"
	foot.forcer_porteurs("vous:2", club)
	load("res://scripts/socle/foot_mercato.gd").demo(m, club)
	foot.renforts = m.renforts
	foot.oublier_effectifs()
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(centre)
	var b: Control = load("res://scripts/socle/bureau.gd").new()
	b.set("club", club)
	centre.add_child(b)
	await process_frame

	b.call("aller", "tactique")
	await process_frame
	var v: Dictionary = P.vue()
	var n_bureau: int = v.boutons.size()
	check(n_bureau > 3, "le bureau seul : %d boutons" % n_bureau)
	var C: Node = root.get_node("Carnet")
	C.ouvrir_sur("boite")
	await process_frame
	await process_frame
	v = P.vue()
	
	var du_bureau: Array = v.boutons.filter(func(x): return b.is_ancestor_of(P._reperes[x.id]) if P._reperes[x.id] is Node else false)
	check(du_bureau.is_empty(), "carnet ouvert par-dessus : plus aucun bouton du bureau (%d)" % du_bureau.size())
	check(not v.boutons.is_empty(), "  mais ceux du carnet (%d)" % v.boutons.size())
	C.toggle()
	await process_frame
	v = P.vue()
	check(v.boutons.size() == n_bureau, "carnet refermé : les boutons du bureau reviennent (%d)" % v.boutons.size())
	# R-031 1) : une recrue du mercato posée dans le onze au bureau, et le carnet la montre.
	var rr: Dictionary = foot.prochain_match(club)
	var base: Dictionary = foot.effectif(club, int(rr.s), int(rr.j))
	var un_a: String = ""
	for id in base:
		if str(base[id].poste) == "A":
			un_a = id
	foot.renforts = func(_s: int, _j: int, _c: String) -> Array:
		return [{"id": club + "/recrue", "prenom": "Iker", "nom": "Recrue", "poste": "A", "age": 24,
			"note": 40, "condition": 100, "moral": 70, "competences": base[un_a].competences}]
	foot.oublier_effectifs()
	b.call("aller", "tactique")
	await process_frame
	var compo: Dictionary = b.get("compo")
	var onze: Array = compo.onze
	# La dernière place du onze est en attaque : la recrue la prend.
	onze[onze.size() - 1] = club + "/recrue"
	b.call("valider")
	await process_frame
	var tac: Dictionary = load("res://scripts/socle/aujourdhui.gd").tactique(foot, club)
	var noms: Array = []
	for l in tac.lignes:
		noms.append_array(l[1])
	check("Recrue" in noms, "le carnet montre le onze validé, recrue comprise (%s)" % ", ".join(noms))
	# R-032 : le clic du pilote se donne dans les coordonnées de l'écran du jeu (1600×900), pas dans celles
	# de la fenêtre (1024×576 sur la tâche) : il tombait plus bas et plus à droite, sur un autre bouton.
	var calque := CanvasLayer.new()
	calque.layer = 60
	root.add_child(calque)
	var cible := Button.new()
	cible.text = "Cible"
	cible.position = Vector2(300, 500)
	cible.size = Vector2(200, 40)
	calque.add_child(cible)
	await process_frame
	var recu := [false]
	cible.pressed.connect(func(): recu[0] = true)
	await P._clic(cible.get_global_rect().get_center())
	check(recu[0], "le clic aux coordonnées du bouton arrive à ce bouton")
	calque.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	print("\n%d échec(s)" % fails)
	quit(1 if fails > 0 else 0)
