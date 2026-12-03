extends "res://tests/lite_test.gd"
## Synth output is the whole audio layer, so check the streams are real.


func test_one_shots_have_expected_length() -> void:
	var hit := Synth.thump(0.2, 170.0, 60.0, 0.9)
	assert_eq(hit.data.size(), int(0.2 * Synth.RATE) * 2)
	assert_eq(hit.loop_mode, AudioStreamWAV.LOOP_DISABLED)
	assert_true(Synth.whoosh(0.1).data.size() > 0)
	assert_true(Synth.clank(0.1).data.size() > 0)


func test_music_layers_loop_and_stay_in_sync() -> void:
	var base := Synth.music_loop(false)
	var combat := Synth.music_loop(true)
	assert_eq(base.loop_mode, AudioStreamWAV.LOOP_FORWARD)
	assert_eq(base.data.size(), combat.data.size())
	assert_eq(base.loop_end, int(Synth.STEP_SECONDS * Synth.RATE) * Synth.LOOP_STEPS)


func test_synthesis_is_deterministic() -> void:
	assert_eq(Synth.thump(0.1, 170.0, 60.0, 0.9).data, Synth.thump(0.1, 170.0, 60.0, 0.9).data)
