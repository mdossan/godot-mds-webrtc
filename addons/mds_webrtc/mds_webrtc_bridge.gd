class_name MdsWebRtcBridge extends Resource

signal lobby_creation_requested
signal lobby_join_requested(lobby_id: String)
signal lobbies_list_requested
signal player_name_changed

@export var lobbies: Array[Dictionary] = []

@export var players: Array[String] = []
@export var player_ids: Array[int] = []
@export var ready_players: Dictionary[int, bool] = {}
@export var player_names_by_player_ids: Dictionary[int, String] = {}

@export var is_host: bool = false
@export var host_id: int = 1
@export var player_id: int = randi_range(2, 9_999_999)
@export var player_name: String = ""
