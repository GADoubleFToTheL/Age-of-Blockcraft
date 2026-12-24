# Narrating the world (ui-accessibility reference)

Screen readers read controls, not the world. To describe objects, places and tutorials, speak through `DisplayServer`.

- Turn on Project Settings > Audio > General > Text To Speech (`audio/general/text_to_speech`, off by default). Off,
  speech starts on the first call, and that line is late or lost.
- On demand only. One assist action speaks what is focused (hovered, aimed at, held) and the same action stops it. Never
  speak on hover, grab or focus by itself, because it drowns out the game. Use a tap, not a toggle: players forget a
  toggle is on. Tutorial prompts are the exception and speak when they appear.
- Focus moving to something else stops a description (`DisplayServer.tts_stop()`) and does not start another.
- Order: state, name, short description ("hovering, star shades, sunglasses with star-shaped lenses"). The short,
  always-present parts come first, so players can stop early. Leave out lore and jokes, as web alt text does: players
  take them for clues, and shorter lines are spoken sooner.
- Duck music and effects from the tap until the line ends or is cancelled. The dip shows the tap was heard, even while
  the engine is still generating speech, and the return shows the line is over. Duck other audio; never pause or delay it.

  ```gdscript
  var _line: int = 0  # the utterance in progress
  var _music: int = AudioServer.get_bus_index("Music")
  var _music_volume: float = 0.0  # what the player set, restored afterwards
  var _ducked: bool = false

  func _ready() -> void:
  	DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _done)
  	DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _done)

  func say(text: String) -> void:
  	var voices: PackedStringArray = DisplayServer.tts_get_voices_for_language(TranslationServer.get_locale().get_slice("_", 0))
  	if voices.is_empty():
  		return  # no speech engine: show the text instead
  	if not _ducked:
  		_music_volume = AudioServer.get_bus_volume_db(_music)
  	_ducked = true
  	_line += 1
  	AudioServer.set_bus_volume_db(_music, _music_volume - 12.0)  # from the tap, not the first word
  	DisplayServer.tts_speak(text, voices[0], 50, 1.0, 1.0, _line, true)

  func _done(id: int) -> void:
  	if id == _line:  # a replaced line reports too
  		_ducked = false
  		AudioServer.set_bus_volume_db(_music, _music_volume)
  ```
- OS speech is not positional, so also play a short cue from an `AudioStreamPlayer3D` at the object. Its
  direction and loudness say where the object is.
- More channels: an outline on interactable and important static objects in a colour that contrasts with the scene
  (the contrast matters more than the hue); named areas placed by hand, announced while aiming and again on arrival.
- The mode can be turned on without sight, by a key press that needs no menu, and the game says how at
  first start.
