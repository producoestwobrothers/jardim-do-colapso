extends SceneTree
## Testes headless do menu e dos modos de jogo (sem câmera): menu inicial,
## pausa com Esc, continuar, troca de modo e painel de erro.
## Rodar:
##   tools\Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/test_menu.gd

var _fails := 0
var _checks := 0


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("[test] FALHA (menu): %s" % msg)


func _esc() -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = "ui_cancel"
	ev.pressed = true
	return ev


func _initialize() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var menu: GameMenu = main.menu

	print("[test] -- menu inicial")
	_check(main.menu_open and menu.view == GameMenu.View.INITIAL, "abre no menu inicial")
	_check(main.controls_locked and not main.camera_mode, "inicial trava controles e fica sem camera")
	_check(not paused, "inicial nao pausa a arvore")
	_check(menu.buttons.size() == 3, "menu inicial tem 3 botoes (veio %d)" % menu.buttons.size())
	_check(main.player != null and main.powers != null, "mundo e jogador montados")

	print("[test] -- jogar sem camera")
	menu.mode_chosen.emit(false)
	_check(not main.menu_open and menu.view == GameMenu.View.HIDDEN, "escolher sem camera fecha o menu")
	_check(not main.controls_locked and not main.camera_mode, "modo sem camera destrava e nao liga camera")

	print("[test] -- pausa e continuar (Esc)")
	main.request_pause()
	_check(paused and main.menu_open and menu.view == GameMenu.View.PAUSE, "Esc em jogo abre pausa e pausa a arvore")
	_check(main.controls_locked, "pausa trava controles")
	_check(menu.buttons.size() == 4, "pausa tem 4 botoes (veio %d)" % menu.buttons.size())
	menu._unhandled_input(_esc())
	_check(not paused and not main.menu_open and not main.controls_locked, "Esc na pausa retoma o jogo")

	print("[test] -- trocar modo pela pausa (sem camera = atual)")
	main.request_pause()
	menu.mode_chosen.emit(false)
	_check(not paused and not main.menu_open and not main.controls_locked, "escolher o modo atual na pausa retoma")

	print("[test] -- painel de erro da camera")
	main._show_camera_error()
	_check(menu.view == GameMenu.View.ERROR and main.menu_open and main.controls_locked, "erro abre painel de erro")
	_check(not paused, "erro nao deixa a arvore pausada")
	_check(menu.buttons.size() == 2, "erro tem 2 botoes (veio %d)" % menu.buttons.size())
	menu._unhandled_input(_esc())
	_check(not main.menu_open and not main.controls_locked and not paused, "Esc no erro cai em jogar sem camera")

	print("[test] %s: %d checagens, %d falhas" % ["OK" if _fails == 0 else "FALHOU", _checks, _fails])
	main.queue_free()
	await process_frame
	quit(1 if _fails > 0 else 0)
