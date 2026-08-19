class_name PlayerJoinedHandler

static func handle(mds_webrtc: MdsWebRTC, data: Dictionary) -> void:
	var new_player_id: int = data.get("playerId")
	var new_player_name: String = data.get("playerName")
	mds_webrtc._create_webrtc_connection_between_player(new_player_id)
	mds_webrtc.bridge.player_ids.append(new_player_id)
	mds_webrtc.bridge.players.append(new_player_name)
	mds_webrtc.bridge.player_names_by_player_ids[new_player_id] = new_player_name
	mds_webrtc.bridge.emit_changed()
	print_debug("[MdsWebRTC][%s]: Receiving `PLAYER_JOINED` event from signaling server" % mds_webrtc.bridge.player_id)
