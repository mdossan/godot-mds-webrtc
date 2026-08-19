class_name MdsWebRTC extends Node

#region signals

signal socket_ready
signal game_started(peer_ids: Array[int])
signal remote_game_started()
signal new_player_joined(new_player_id: int)
signal lobby_created()
signal received_lobbies(lobbies: Array[Dictionary])
signal players_in_lobby(players_names: Array[String])
signal player_is_ready(player_id: int)

#endregion

#region variables

@export var bridge: MdsWebRtcBridge = preload("res://addons/mds_webrtc/mds_webrtc_bridge.tres")
@export var game_key: String
@export var websocket_url: String = "ws://localhost:4242"

var webrtc = WebRTCMultiplayerPeer.new()

#endregion

#region Godot's Lifecyles

func _ready() -> void:
	print("[MdsWebRTC][_ready]: Start")
	%MdsSocketClient.websocket_url = websocket_url
	multiplayer.peer_connected.connect(_on_peer_connected)
	bridge.lobby_creation_requested.connect(create_lobby)
	bridge.lobbies_list_requested.connect(list_lobbies)
	bridge.player_name_changed.connect(set_player_name)
	bridge.lobby_join_requested.connect(join_lobby)
	print("[MdsWebRTC][_ready]: OK")

func _process(_delta):
	webrtc.poll()

#endregion

#region Public

func set_player_name(new_player_name: String) -> void:
	bridge.player_name = new_player_name

func create_lobby():
	print("[MdsWebRTC][create_lobby]: Lobby creation started")
	if bridge.player_name == "":
		push_error("Can't join a lobby with empty `player_name`")
		return
	%MdsSocketClient.init_socket()
	await socket_ready
	%MdsSocketClient.send_data({
		"gameKey": game_key,
		"type": "CREATE_LOBBY",
		"playerName": bridge.player_name,
	})
	webrtc.create_mesh(bridge.player_id)
	multiplayer.multiplayer_peer = webrtc
	set_multiplayer_authority(bridge.player_id)
	bridge.is_host = true
	bridge.host_id = bridge.player_id
	bridge.ready_players[bridge.player_id] = true
	bridge.emit_changed()
	print_debug("[MdsWebRTC] Lobby creation request sent to signaling server")
	%ConnectionCheckerTimer.start()

func list_lobbies():
	%MdsSocketClient.init_socket()
	await socket_ready
	%MdsSocketClient.send_data({ 
		"gameKey": game_key,
		"type": "LIST_LOBBIES",
	})
	print_debug("[MdsWebRTC] Lobby listing request sent to signaling server")


func join_lobby(lobby_id: String):
	if bridge.player_name == "":
		push_error("Can't join a lobby with empty `player_name`")
		return
	webrtc.create_mesh(bridge.player_id)
	multiplayer.multiplayer_peer = webrtc
	%MdsSocketClient.send_data({
		"gameKey": game_key,
		"type": "JOIN_LOBBY",
		"lobbyId": lobby_id,
		"playerName": bridge.player_name,
	})
	set_multiplayer_authority(int(lobby_id))
	bridge.is_host = false
	bridge.host_id = int(lobby_id)
	bridge.ready_players[bridge.player_id] = true
	bridge.emit_changed()

func start_game():
	%MdsSocketClient.close()
	var peer_ids: Array[int] = []
	peer_ids.assign(webrtc.get_peers().keys())
	peer_ids.push_front(bridge.player_id)
	game_started.emit(peer_ids)
	start_game_for_remote_players.rpc()

#endregion

#region Private

func _on_ice_candidate(media: String, index: int, ice_name: String, destination_player_id: int):
	%MdsSocketClient.send_data({
		"gameKey": game_key,
		"type": "ICE",
		"sourcePlayerId": bridge.player_id,
		"destinationPlayerId": destination_player_id,
		"media": media,
		"index": index,
		"name": ice_name,
	})

func _handle_session_creation(type: String, sdp: String, dest_player_id: int):
	webrtc.get_peer(dest_player_id).get("connection").set_local_description(type, sdp)
	if type == "offer":
		# This SDP is an offer, it will be transmitted to the newly connected player
		# It is initiated from create_webrtc_connection_between_player
		%MdsSocketClient.send_data({
			"gameKey": game_key,
			"type": "OFFER",
			"playerId": bridge.player_id,
			"newPlayerId": dest_player_id,
			"sdp": sdp,
		})
	else:
		# This SDP answer is created after handling the offer from an already connected player
		# `create_webrtc_connection_from_offer`
		%MdsSocketClient.send_data({
			"gameKey": game_key,
			"type": "ANSWER",
			"sourcePlayerId": bridge.player_id,
			"destinationPlayerId": dest_player_id,
			"sdp": sdp,
		})

func _on_connection_checker_timer() -> void:
	ping.rpc()

func _on_peer_connected(player_id: int) -> void:
	bridge.ready_players[player_id] = true
	bridge.emit_changed()

func _create_webrtc_connection_between_player(remote_player_id: int):
	var peer: WebRTCPeerConnection = WebRTCPeerConnection.new()
	peer.initialize({
		"iceServers": [ { "urls": ["stun:stun.l.google.com:19302"] } ]
	})
	var err = webrtc.add_peer(peer, remote_player_id)
	assert(err == OK, "[%s] Failed to add peer %s" % [bridge.player_id, remote_player_id])
	# Link signals
	peer.session_description_created.connect(_handle_session_creation.bind(remote_player_id))
	peer.ice_candidate_created.connect(_on_ice_candidate.bind(remote_player_id))
	# Create SDP to share with the newly created peer
	peer.create_offer()

func _create_webrtc_connection_from_offer(remote_player_id: int, sdp: String):
	# Init a new peer connection
	var peer: WebRTCPeerConnection = WebRTCPeerConnection.new()
	peer.initialize({
		"iceServers": [ { "urls": ["stun:stun.l.google.com:19302"] } ]
	})
	# Add peer to WebRTCMultiplayerPeer
	var err = webrtc.add_peer(peer, remote_player_id)
	assert(err == OK, "[%s] Failed to add peer %s" % [bridge.player_id, remote_player_id])
	# Link signals
	peer.session_description_created.connect(_handle_session_creation.bind(remote_player_id))
	peer.ice_candidate_created.connect(_on_ice_candidate.bind(remote_player_id))
	# Load the provided remote SDP
	peer.set_remote_description("offer", sdp)

#endregion

#region RPCs

@rpc("authority", "call_remote", "reliable")
func ping():
	pong.rpc_id(get_multiplayer_authority(), multiplayer.get_unique_id(), multiplayer.get_peers().size())

@rpc("any_peer", "call_remote", "reliable")
func pong(remote_player_id: int, number_of_connections: int):
	bridge.ready_players[remote_player_id] = true
	bridge.emit_changed()

@rpc("authority", "call_remote", "reliable")
func start_game_for_remote_players():
	remote_game_started.emit()

#endregion
