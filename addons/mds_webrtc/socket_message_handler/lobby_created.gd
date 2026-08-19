class_name LobbyCreatedHandler

static func handle(mds_webrtc: MdsWebRTC, data: Dictionary) -> void:
	print_debug("[MdsWebRTC]: Receiving `LOBBY_CREATED` event from signaling server")
	mds_webrtc.bridge.players.append(mds_webrtc.bridge.player_name)
	mds_webrtc.bridge.player_ids.append(mds_webrtc.bridge.player_id)
	mds_webrtc.bridge.player_names_by_player_ids[mds_webrtc.bridge.player_id] = mds_webrtc.bridge.player_name
	mds_webrtc.bridge.emit_changed()
	mds_webrtc.lobby_created.emit()
