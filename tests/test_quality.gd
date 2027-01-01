extends "res://../tests/support/suite.gd"

const BUDGET := 12.5
const DT := 1.0 / 72.0
const UNDER_LINE := Quality.Governor.LINE - 0.01
const OVER_LINE := (Quality.Governor.LINE + Quality.Governor.CLIFF) / 2.0
const PAST_CLIFF := (Quality.Governor.CLIFF + 1.0) / 2.0


func _initialize() -> void:
	_every_step_draws_less()
	_frames_over_budget_step_down_at_once()
	_frames_past_the_cliff_step_down_at_once()
	_a_badly_late_frame_steps_down_two()
	_one_late_frame_is_not_enough()
	_a_missed_refresh_over_the_line_steps_down()
	_calm_steps_back_up_after_a_spell()
	_an_undone_step_up_waits_twice_as_long()
	_a_spike_after_a_step_up_slows_only_that_step()
	_the_ladder_has_ends()
	_an_average_over_the_line_steps_down_before_frames_run_late()
	_a_step_up_waits_for_room_for_what_the_step_down_saved()
	_an_unmeasured_step_up_waits_for_room_for_an_estimate()
	_a_measured_cost_follows_the_frame()
	_a_measured_cost_is_never_under_the_estimate()
	_a_step_up_waits_a_second_after_a_missed_refresh()
	_every_other_refresh_held_by_the_cpu_still_climbs()
	_a_step_up_into_every_other_refresh_is_not_retried()
	_a_held_step_reaches_its_knobs()
	_every_other_refresh_under_the_line_steps_neither_way()
	_a_step_under_way_is_judged_only_by_frames_past_the_cliff()
	_a_pause_is_not_every_other_refresh()
	_the_frames_after_a_stall_are_not_judged()
	_a_stall_with_the_gpu_under_the_line_costs_no_lasting_step()
	_an_uneven_low_rate_is_judged()
	_a_load_that_comes_and_goes_does_not_flicker()
	_a_climb_undone_at_once_keeps_its_cost()
	_a_second_stall_soon_after_the_climb_gives_its_step_back_too()
	_a_step_down_past_several_levels_prices_each_by_its_share()
	_a_step_down_goes_as_far_as_the_last_ones_saving_says()
	_a_step_held_close_under_the_line_is_given_back()
	_a_step_just_over_the_line_is_not_tried_for_ever()
	_an_average_the_timer_may_be_out_by_steps_nothing_down()
	_a_moment_without_room_ends_no_quick_way_back()
	_a_step_a_stall_took_is_given_back_once_a_file_drawn_since_is_gone()
	_a_step_a_file_leaves_room_for_is_climbed_to()
	_every_stall_of_a_file_arriving_gives_its_steps_back()
	_a_stall_every_few_seconds_gives_each_step_back_in_time()
	_the_way_back_is_priced_by_the_frames_either_side_of_the_stall()
	_load_that_came_after_a_stall_ends_no_quick_way_back()
	_a_way_back_given_up_is_taken_up_again()
	_a_step_that_does_not_hold_is_not_climbed_to_for_ever()
	_a_fall_past_steps_without_a_share_is_split_among_them()
	_a_step_given_to_a_file_is_not_owed()
	_a_step_no_move_priced_is_given_back()
	_stalls_after_each_climb_keep_no_step_down()
	_a_jitter_takes_no_step_from_twice()
	_a_fall_counts_each_steps_longest_wait()
	_what_holds_a_step_down_is_said()
	_refreshes_the_runtime_holds_after_a_stall_keep_no_step()
	_a_stall_that_halves_the_rate_takes_few_moves_and_gives_them_back()
	_a_climb_undone_at_once_does_not_price_its_step_by_the_stall()
	_a_step_is_priced_without_the_file_or_the_spike_beside_it()
	_a_stall_as_a_step_is_climbed_to_prices_none_under_it()
	_a_spike_that_outlasts_its_step_down_is_no_load_that_stays()
	_a_load_that_comes_and_goes_is_not_climbed_after_at_each_lull()
	_a_step_priced_with_refreshes_held_is_priced_again_at_the_full_rate()
	_refreshes_held_through_a_load_past_the_line_leave_no_quick_way_back()
	_a_stall_on_the_way_back_from_another_keeps_the_step_it_took()
	_a_turn_to_a_dearer_view_that_fits_gives_its_step_back()
	_load_that_comes_and_goes_waits_the_longest_calm()
	_load_that_leaves_no_room_after_a_step_down_holds_it_until_it_goes()
	_a_stall_that_lifts_the_average_over_the_line_is_given_back()
	_a_stall_minutes_after_a_burst_of_them_waits_no_longer()
	_calm_from_before_a_file_was_priced_takes_no_step_up()
	_frames_steadily_four_refreshes_apart_step_down()
	_frames_the_player_does_not_see_step_nothing_down()
	_every_other_refresh_held_by_the_cpu_steps_nothing_down()
	_nothing_branches_on_the_headset_or_the_build()
	_every_headset_starts_conservative_and_climbs_to_what_it_holds()
	_a_flat_window_is_governed_to_its_own_pace()
	_a_rung_no_knob_of_the_headset_tells_apart_is_passed_by()
	_an_unsettled_step_is_not_followed_into_one_that_pops()
	_a_step_up_that_shows_at_once_waits_longest_and_longer_each_time_undone()
	_every_pipeline_a_rung_draws_with_is_primed()
	_priming_ends_with_no_gpu_time_read()
	_a_density_map_that_costs_the_frame_comes_off()
	_a_density_map_that_saves_stays_on()
	_a_frame_that_makes_every_refresh_keeps_the_map()
	_the_density_map_is_tried_again_once_calm()
	_a_map_suddenly_dear_comes_off_at_once()
	_a_pinned_step_holds_the_density_map()
	_a_file_is_priced_by_what_its_frames_measure()
	_a_file_past_the_headroom_off_the_view_is_never_drawn_in_it()
	_a_file_is_priced_at_the_width_it_stands_at()
	_a_file_is_judged_by_its_frames_in_the_scene()
	_the_ladder_is_not_stepped_by_a_file_tried_in_the_scene()
	_a_step_gives_way_to_a_file()
	_a_second_figure_past_the_line_leaves_the_first_its_price()
	_a_figure_not_yet_drawn_leaves_the_one_that_is()
	_a_turn_of_the_view_is_no_part_of_a_files_price()
	_one_bad_reading_holds_no_file_out_for_good()
	_a_file_is_held_to_each_line_by_its_median()
	_a_file_refused_in_the_scene_asks_for_a_step_by_what_it_took_there()
	_what_was_read_at_a_dearer_step_holds_no_file_out_at_a_lower()
	_a_dearer_second_reading_brings_no_early_retry()
	_a_file_is_read_while_the_main_thread_makes_the_refresh()
	_a_file_dear_off_the_view_is_not_drawn_again_as_the_headroom_swings()
	_a_figure_gone_further_off_is_tried_again()
	_the_wearers_own_body_gives_way_to_a_player_it_keeps_out()
	_what_a_file_once_took_off_the_view_brings_no_steady_reading()
	_two_refusals_by_the_main_thread_agree_wherever_they_were_read()
	_the_main_thread_is_past_its_line_only_while_it_stays()
	_the_gpus_refusals_agree_only_of_one_figure()
	_only_the_main_threads_own_refusals_agree_as_its()
	_the_wearers_own_body_is_held_to_what_it_mostly_takes()
	_a_price_and_a_refusal_are_kept_apart()
	_a_step_given_way_is_climbed_back_as_a_files()
	await _a_figure_is_priced_where_it_stands()
	_a_file_waits_for_both_its_figures()
	_a_file_asks_for_a_step_once_a_measuring()
	_offers_sat_out_stop_doubling()
	_a_file_refused_in_the_scene_is_measured_there_again()
	_a_file_is_drawn_the_dearest_way_its_headroom_takes()
	_a_file_still_compiling_in_the_scene_is_not_priced()
	_a_file_is_drawn_off_the_view_while_its_figure_stands_in()
	_dear_frames_refuse_a_file_without_the_median()
	_a_read_let_go_while_its_figure_is_built_leaves_none()
	_a_file_is_held_to_the_main_threads_headroom_too()
	_a_wearers_own_file_is_priced_as_they_see_it()
	_the_main_threads_time_holds_no_wait()
	_the_headroom_leaves_out_what_is_drawn_off_the_view()
	finish()


## The load stays past the second that tells it from a spike.
func _down(g: Quality.Governor) -> void:
	_feed(g, BUDGET * 1.1, 2 + Quality.Governor.SETTLE_FRAMES)
	_feed(g, BUDGET * UNDER_LINE, 72 * 3)


func _feed(g: Quality.Governor, ms: float, frames: int) -> int:
	for i in frames:
		g.step(ms, BUDGET, DT)
	return g.level


func _feed_until(g: Quality.Governor, ms: float, frames: int, level: int, period := BUDGET) -> int:
	for i in frames:
		if g.level == level:
			break
		g.step(ms, period, DT)
	return g.level


func _every_step_draws_less() -> void:
	var steps := Quality.ladder
	for i in steps.size() - 1:
		var a := steps[i]
		var b := steps[i + 1]
		var drawn_less := b.render_scale < a.render_scale or b.msaa < a.msaa or (a.reflections and not b.reflections) or b.foveation > a.foveation
		check(b.grass_m <= a.grass_m and b.flowers_m <= a.flowers_m and b.blob_detail <= a.blob_detail and b.stone_near_m <= a.stone_near_m and b.ivy_m <= a.ivy_m and (a.shadows or not b.shadows) and b.scale_3d <= a.scale_3d and b.render_scale <= a.render_scale and b.msaa <= a.msaa and (a.reflections or not b.reflections) and (a.soft_shadows or not b.soft_shadows) and b.foveation >= a.foveation and (a.files or not b.files) and (a.rooms or not b.rooms), "step %d draws no more than step %d" % [i + 1, i])
		check(drawn_less or b.grass_m < a.grass_m or b.flowers_m < a.flowers_m or b.blob_detail < a.blob_detail or b.stone_near_m < a.stone_near_m or b.ivy_m < a.ivy_m or (a.shadows and not b.shadows) or b.scale_3d < a.scale_3d or (a.files and not b.files), "step %d draws less than step %d" % [i + 1, i])
		check(not drawn_less or i < Quality.START, "only the steps above the start change how the view is drawn, step %d does" % (i + 1))
	for i in steps.size():
		check(steps[i].msaa != Viewport.MSAA_DISABLED, "step %d keeps anti-aliasing on" % i)
		check(steps[i].grass_m * Flora.GRASS_SURVIVORS_FROM >= Flora.GRASS_LOD_BEGIN + Flora.GRASS_LOD_BAND, "step %d keeps its survivors until the rest have sunk away" % i)
	for i in steps.size():
		check(steps[i].files == (i < steps.size() - 1), "only the last step draws people without their own files: step %d" % i)
		check(steps[i].rooms == (i < steps.size() - 2), "only the last two steps leave the rooms unlit: step %d" % i)
	var q := Quality.new(Callable(), null, null)
	check(q.governor.bottom == steps.size() - 1, "the governor's bottom is the ladder's last step")
	q.pin = 99
	check(q.step() == steps.size() - 1, "a pin past the bottom holds the bottom")
	q.free()


func _frames_over_budget_step_down_at_once() -> void:
	var g := Quality.Governor.new(10)
	check(_feed(g, BUDGET * 1.1, 2) == 1, "two frames over budget step down one")
	check(_feed(g, BUDGET * 1.1, Quality.Governor.SETTLE_FRAMES) == 1, "the timer gets frames to catch up after a step")
	check(_feed(g, BUDGET * 1.1, 2) == 2, "still over budget, it keeps stepping down")


## The Steam Frame's runtime holds every other refresh once its GPU time nears the period, short of the budget.
func _frames_past_the_cliff_step_down_at_once() -> void:
	var g := Quality.Governor.new(10)
	_feed(g, BUDGET * 0.5, 72)
	check(_feed(g, BUDGET * PAST_CLIFF, 2) == 1, "two frames past the cliff step down one")
	_feed(g, BUDGET * PAST_CLIFF, Quality.Governor.SETTLE_FRAMES)
	for i in 60:
		g.step(BUDGET * (PAST_CLIFF + 0.06 - 0.002 * i), BUDGET, DT)
	check(g.level == 1, "frames past it falling as they jitter take no more before the step's second is in: %d" % g.level)
	var at := _feed(g, BUDGET * PAST_CLIFF, 20)
	check(at > 1, "they do once it is")
	_feed(g, BUDGET * 1.1, Quality.Governor.SETTLE_FRAMES)
	check(_feed(g, BUDGET * 1.1, 2) == at + 1, "and frames over budget step on before it, from %d to %d" % [at, g.level])
	g = Quality.Governor.new(10)
	check(_feed(g, BUDGET * PAST_CLIFF, 2) == 1, "from the first frames too")
	_feed(g, BUDGET * 0.5, 72 * 2)
	g.step(BUDGET * 0.5, BUDGET, 2.0)
	_feed(g, BUDGET * 0.5, Quality.Governor.SETTLE_FRAMES)
	check(_feed(g, BUDGET * PAST_CLIFF, 2) == 2, "and the first after a pause")
	g = Quality.Governor.new(10)
	_feed(g, BUDGET * 0.5, 72)
	for i in 72:
		g.step(BUDGET * (PAST_CLIFF if i % 2 == 0 else OVER_LINE), BUDGET, DT)
	check(g.level == 0, "frames past the cliff one at a time leave the ladder alone")


func _a_badly_late_frame_steps_down_two() -> void:
	var g := Quality.Governor.new(10)
	check(_feed(g, BUDGET * 1.5, 2) == 2, "frames a quarter over budget step down two")


func _one_late_frame_is_not_enough() -> void:
	var g := Quality.Governor.new(10)
	for i in 50:
		g.step(BUDGET * 1.1 if i % 2 == 0 else BUDGET * 0.8, BUDGET, DT)
	check(g.level == 0, "isolated late frames leave the ladder alone")


func _a_missed_refresh_over_the_line_steps_down() -> void:
	var g := Quality.Governor.new(10)
	_feed(g, BUDGET * UNDER_LINE, 72)
	g.step(BUDGET * OVER_LINE, BUDGET, DT * 2.0)
	check(_feed(g, BUDGET * 0.5, 72 * 2) == 0, "a single refresh missed with the GPU over the line, the frames after under it, leaves the ladder alone")
	g.step(BUDGET * OVER_LINE, BUDGET, DT * 2.0)
	g.step(BUDGET * OVER_LINE, BUDGET, DT)
	check(g.level == 2, "one the next frame repeats over the line steps down two at once: %d" % g.level)
	g = Quality.Governor.new(10)
	_feed(g, BUDGET * UNDER_LINE, 72)
	g.step(BUDGET * OVER_LINE, BUDGET, DT)
	g.step(BUDGET * OVER_LINE, BUDGET, DT * 2.0)
	check(g.level == 2, "as does one after a frame over the line: %d" % g.level)
	g = Quality.Governor.new(10)
	_feed(g, BUDGET * 0.5, 72)
	g.step(BUDGET * 0.5, BUDGET, DT * 2.0)
	check(g.level == 0, "one the CPU held leaves the ladder alone")
	_feed(g, BUDGET * 0.5, 36)
	_feed(g, BUDGET * OVER_LINE, 2)
	check(g.level == 0, "nor counts with frames over the line after the frames under it")
	g = Quality.Governor.new(10)
	_feed(g, BUDGET * UNDER_LINE, 72)
	g.step(BUDGET * OVER_LINE, BUDGET, DT * 2.0)
	g.step(BUDGET * OVER_LINE, BUDGET, 2.0)
	_feed(g, BUDGET * OVER_LINE, Quality.Governor.SETTLE_FRAMES + 2)
	check(g.level == 0, "a miss before a pause does not count with frames over the line after it")
	g = Quality.Governor.new(10)
	_feed(g, BUDGET * UNDER_LINE, 72)
	g.step(BUDGET * OVER_LINE, BUDGET, DT * 2.0)
	g.step(BUDGET * OVER_LINE, BUDGET, DT * 2.0)
	_feed(g, BUDGET * OVER_LINE, Quality.Governor.SETTLE_FRAMES)
	g.step(BUDGET * OVER_LINE, BUDGET, DT * 2.0)
	g.step(BUDGET * OVER_LINE, BUDGET, DT * 2.0)
	check(g.level == 2, "a miss reading no lower than the one that stepped down waits for the average: %d" % g.level)
	_feed_dt(g, BUDGET * (Quality.Governor.LINE + 0.01), 24, DT * 2.0)
	check(g.level == 2, "readings lower but past the line wait while refreshes are held: %d" % g.level)
	_feed_dt(g, BUDGET * (Quality.Governor.LINE + 0.01), 48, DT * 2.0)
	check(g.level > 2, "and step on 2 s after the last: %d" % g.level)


func _calm_steps_back_up_after_a_spell() -> void:
	var g := Quality.Governor.new(10)
	_down(g)
	check(_feed(g, BUDGET * UNDER_LINE, 72 * 5) == 1, "near the line it holds its step")
	check(_feed(g, BUDGET * 0.1, int(72 * 1.7)) == 1, "a short calm is not enough")
	check(_feed_until(g, BUDGET * 0.1, 72, 0) == 0, "two calm seconds step back up")
	check(_feed(g, BUDGET * OVER_LINE, 6 + 36) == 0, "a step up gets a second's average")
	check(_feed(g, BUDGET * OVER_LINE, 50) == 1, "before frames over the line step down again")


func _an_undone_step_up_waits_twice_as_long() -> void:
	var g := Quality.Governor.new(10)
	_down(g)
	_feed(g, BUDGET * 0.1, 72 * 3)
	check(g.level == 0, "stepped back up")
	_down(g)
	check(g.level == 1, "and straight back down")
	check(_feed(g, BUDGET * 0.1, 72 * 3) == 1, "the next step up waits longer")
	check(_feed(g, BUDGET * 0.1, 72 * 2) == 0, "four calm seconds")


func _a_spike_after_a_step_up_slows_only_that_step() -> void:
	var g := Quality.Governor.new(10)
	_feed(g, BUDGET * 1.1, 3 * (2 + Quality.Governor.SETTLE_FRAMES))
	check(g.level == 3, "three steps down")
	_feed(g, BUDGET * UNDER_LINE, 72)
	_feed(g, BUDGET * 0.1, 72 * 3)
	check(g.level == 2, "one step back up")
	_feed(g, BUDGET * 1.1, 3 * (2 + Quality.Governor.SETTLE_FRAMES))
	check(g.level == 5, "and three down again")
	_feed(g, BUDGET * UNDER_LINE, 72)
	check(_feed(g, BUDGET * 0.1, 72 * 3) == 4, "steps the ladder fell through keep their two seconds")


func _the_ladder_has_ends() -> void:
	var g := Quality.Governor.new(3)
	check(_feed(g, BUDGET * 2.0, 200) == 3, "it stops at the bottom")
	check(_feed(g, 1.0, 72 * 400) == 0, "and at the top")


## The governor may reach any rung mid-play.
func _every_pipeline_a_rung_draws_with_is_primed() -> void:
	var primed := Quality.primed()
	var drawn := {}
	for n in primed:
		var s := Quality.ladder[n]
		drawn[[s.render_scale, s.msaa, s.reflections, s.shadows, s.scale_3d, s.foveation > 0]] = true
	for s in Quality.ladder:
		check(drawn.has([s.render_scale, s.msaa, s.reflections, s.shadows, s.scale_3d, s.foveation > 0]), "a rung's pipelines are primed")
	check(primed[-1] == Quality.START, "priming ends where the governor starts")


func _an_average_over_the_line_steps_down_before_frames_run_late() -> void:
	var g := Quality.Governor.new(10)
	check(_feed(g, BUDGET * OVER_LINE, 36) == 0, "the first second sets the average")
	check(_feed(g, BUDGET * OVER_LINE, 40) == 1, "then frames under the budget but over the line step down")
	check(_feed(g, BUDGET * OVER_LINE, 36) == 1, "and wait a second to see what that saved")
	check(_feed(g, BUDGET * OVER_LINE, 50) == 2, "before stepping again")
	g = Quality.Governor.new(10)
	_feed(g, BUDGET * 4.0, 1)
	check(_feed(g, BUDGET * 0.3, 72 * 2) == 0, "an average a burst left over the line, the frames now under it, steps nothing down")


func _a_step_up_waits_for_room_for_what_the_step_down_saved() -> void:
	var g := Quality.Governor.new(10)
	_feed(g, BUDGET * OVER_LINE, 36)
	_feed(g, BUDGET * 1.1, 2 + Quality.Governor.SETTLE_FRAMES)
	_feed(g, BUDGET * 0.75, 72)
	check(_feed(g, BUDGET * 0.75, 72 * 10) == 1, "no step up the saving would take back over the line")
	check(_feed(g, BUDGET * 0.5, 72 * 4) == 0, "until the scene leaves room for it")
	var h := Quality.Governor.new(10)
	_feed(h, BUDGET * OVER_LINE, 36)
	_feed(h, BUDGET * 1.1, 2 + Quality.Governor.SETTLE_FRAMES)
	_feed(h, BUDGET * 0.75, 72)
	check(_feed(h, BUDGET * 0.75, int(72 * (Quality.Governor.CALM_SECONDS_MAX + Quality.Governor.CALM_SECONDS + 1.0))) == 0, "or the saving was measured long ago")


func _an_unmeasured_step_up_waits_for_room_for_an_estimate() -> void:
	var g := Quality.Governor.new(10)
	_down(g)
	var near := Quality.Governor.LINE - Quality.Governor.UNMEASURED / 2.0
	check(_feed(g, BUDGET * near, int(72 * (Quality.Governor.CALM_SECONDS_MAX + 10.0))) == 1, "a cost forgotten is unmeasured, and no step up has less room than the estimate")
	check(_feed(g, BUDGET * 0.5, 72 * 4) == 0, "until there is")


func _a_measured_cost_follows_the_frame() -> void:
	var g := Quality.Governor.new(10)
	_feed(g, BUDGET * 0.6, 72)
	_feed(g, BUDGET * 1.1, 2)
	_feed(g, BUDGET * 0.4, 72 + 2 * Quality.Governor.SETTLE_FRAMES)
	var light := g.cost(1, BUDGET)
	check(g.level == 1 and light > BUDGET * Quality.Governor.UNMEASURED, "a step down measures what it saved")
	_feed(g, BUDGET * 0.58, 72 * 5)
	check(absf(g.cost(1, BUDGET) / light - 0.58 / 0.4) < 0.02, "and costs that share of a heavier frame")
	check(_feed(g, BUDGET * 0.58, 72 * 10) == 1, "which leaves no room under the line for it")


## A step's cost depends on the view as well as the frame.
func _a_measured_cost_is_never_under_the_estimate() -> void:
	var shares := PackedFloat32Array([0.25])
	var g := Quality.Governor.new(10, PackedInt32Array(), 0, shares)
	_feed(g, BUDGET * 0.4, 72)
	_feed(g, BUDGET * 1.1, 2)
	_feed(g, BUDGET * 0.4, 72 + 2 * Quality.Governor.SETTLE_FRAMES)
	check(g.level == 1 and g._cost[1] >= 0.0 and g._cost[1] < 0.25, "a step down in a light view measures a small share: %.3f" % g._cost[1])
	check(g.cost(1, BUDGET) > g._average * 0.25 * Quality.Governor.UNPRICED * 0.99, "the way back takes it for no less than part of its share: %.2f ms" % g.cost(1, BUDGET))
	g._spiked_from = -1
	g.spell = null
	check(_feed(g, BUDGET * 0.7, 72 * 10) == 1, "which leaves no room under the line for it")


func _a_step_up_waits_a_second_after_a_missed_refresh() -> void:
	var g := Quality.Governor.new(10)
	_down(g)
	_feed(g, BUDGET * 0.1, int(72 * (Quality.Governor.CALM_SECONDS - 0.5)))
	g.step(BUDGET * 0.1, BUDGET, DT * 2.0)
	check(_feed(g, BUDGET * 0.1, int(72 * (Quality.Governor.MISSED_SECONDS - 0.1))) == 1, "a calm spell does not step up within a second of a missed refresh")
	check(_feed(g, BUDGET * 0.1, 72) == 0, "it does once the second is past")


func _every_other_refresh_held_by_the_cpu_still_climbs() -> void:
	var g := Quality.Governor.new(10)
	_down(g)
	for i in 72 * 4:
		g.step(BUDGET * 0.3, BUDGET, DT * 2.0)
	check(g.level == 0, "a steady rate the CPU holds is no missed refresh")


## After a step up crosses its cliff the Steam Frame's runtime holds every other refresh for seconds, its GPU times
## high, so the step back down measures nothing saved.
func _a_step_up_into_every_other_refresh_is_not_retried() -> void:
	var g := Quality.Governor.new(10)
	_down(g)
	check(_feed_until(g, BUDGET * 0.4, 72 * 4, 0) == 0, "a step up with room for what the step down saved")
	check(_feed(g, BUDGET * OVER_LINE, Quality.Governor.SETTLE_FRAMES + 72 + 36) == 1, "lands at every other refresh and steps back down")
	_feed(g, BUDGET * OVER_LINE, Quality.Governor.SETTLE_FRAMES + 72)
	check(_feed(g, BUDGET * 0.6, 72 * 30) == 1, "which reads no saving, yet the step up is not taken again")


func _a_held_step_reaches_its_knobs() -> void:
	var terrain := Terrain.new()
	var flora := Flora.new(terrain, Ground.new())
	root.add_child(flora)
	var masonry := Masonry.new(Wall.kinds())
	root.add_child(masonry)
	var parts: Array[Dictionary] = []
	for k in Wall.kinds():
		var buf := PackedFloat32Array()
		buf.resize(k.stride())
		parts.append(Masonry.split(buf, k))
	masonry.place(1, parts)
	var look := Look.build(root, terrain)
	var sun := look.sun
	sun.shadow_enabled = true
	var q := Quality.new(Callable(), null, flora, masonry, look)
	root.add_child(q)
	q.view = SubViewport.new()
	var bottom: Quality.Step = Quality.ladder[-1]
	q.pin = Quality.ladder.size() - 1
	q._process(0.1)
	q._process(0.1)
	check(q._settled, "a step down takes its reaches at once")
	check(flora.blob_detail == bottom.blob_detail, "blob detail changes at once")
	check(flora.grass_reach == bottom.grass_m and flora.flower_reach == bottom.flowers_m, "grass and flowers at the step's reach")
	var ks := Wall.kinds()
	check(ks[Wall.Part.STONE].near == bottom.stone_near_m and ks[Wall.Part.IVY].reach == bottom.ivy_m, "stones and ivy at the step's reach")
	check(ks[Wall.Part.IVY].material.get_shader_parameter("reach") == bottom.ivy_m, "and the leaves shrink away by it")
	check(sun.shadow_enabled == bottom.shadows and is_equal_approx(q.view.scaling_3d_scale, bottom.scale_3d * bottom.render_scale), "the sun's shadows and the 3D resolution at the step's, with no swapchain carrying its scale too")
	check(q.view.msaa_3d == bottom.msaa and look.env.reflected_light_source == Environment.REFLECTION_SOURCE_DISABLED and look.sun.shadow_blur == Look.SHADOW_BLUR, "the step's MSAA, without reflections or soft shadow edges")
	var ivy: Masonry.Chunk = masonry._chunks[Vector3i(0, 0, Wall.Part.IVY)]
	var stone: Masonry.Chunk = masonry._chunks[Vector3i(0, 0, Wall.Part.STONE)]
	check(is_equal_approx(ivy.instance.visibility_range_end, bottom.ivy_m + ks[Wall.Part.IVY].radius()) and stone.far.get_instance_shader_parameter(&"piece_range").x == bottom.stone_near_m, "a chunk already standing takes the step's reaches")
	q.pin = 0
	q._process(0.1)
	q._process(0.1)
	check(not q._settled and flora.grass_reach < Quality.ladder[0].grass_m, "a step up grows its reaches out, unsettled until they arrive")
	for i in 100:
		q._process(0.1)
	check(ks[Wall.Part.STONE].near == Quality.ladder[0].stone_near_m and ks[Wall.Part.IVY].reach == Quality.ladder[0].ivy_m, "back at the top, they return")
	check(sun.shadow_enabled and q.view.scaling_3d_scale == 1.0, "and so do the shadows and the full 3D resolution")
	check(q.view.msaa_3d == Viewport.MSAA_4X and look.env.reflected_light_source == Environment.REFLECTION_SOURCE_SKY and look.sun.shadow_blur == Look.SHADOW_BLUR_SOFT, "and 4x MSAA, the sky's reflections and soft shadow edges")
	look.free()
	q.view.free()
	q.free()
	masonry.free()
	flora.free()


func _every_other_refresh_under_the_line_steps_neither_way() -> void:
	var g := Quality.Governor.new(10, PackedInt32Array(), 3)
	check(_feed_dt(g, BUDGET * 0.7, 36 * 15, DT * 2.0) == 3, "fifteen seconds at every other refresh, the timer under the line with room for a step up, step nothing down, nor up")
	check(_feed_dt(g, BUDGET * OVER_LINE, 3, DT * 2.0) == 5, "the timer over it, they step down two at once")


func _nothing_branches_on_the_headset_or_the_build() -> void:
	var model := RegEx.create_from_string("get_model_name|OS\\.get_name\\(\\)|\"(Quest|Steam Frame|Lepton|Pico)[^\"]*\"")
	# Android's photo folder is a storage fact, not a choice of what to draw.
	var feature := RegEx.create_from_string("OS\\.has_feature\\((?!\"android\"\\))[^)]*\\)")
	for f in DirAccess.get_files_at("res://src"):
		# play_log.gd alone records the device's name.
		if not f.ends_with(".gd") or f == "play_log.gd":
			continue
		var text := FileAccess.get_file_as_string("res://src".path_join(f))
		for m in model.search_all(text):
			check(false, "%s reads the headset or the platform: %s" % [f, m.get_string()])
		for m in feature.search_all(text):
			check(false, "%s branches on the build: %s" % [f, m.get_string()])
	for line in FileAccess.get_file_as_string("res://export_presets.cfg").split("\n"):
		if line.begins_with("custom_features="):
			check(line == "custom_features=\"\"", "an export preset carries a feature the game could branch on: %s" % line)


func _every_headset_starts_conservative_and_climbs_to_what_it_holds() -> void:
	var shares := Quality.shares(true)
	var fast := Quality.Governor.new(Quality.ladder.size() - 1, Quality.popping(), Quality.START, shares)
	check(Quality.START == Quality.DRAWN.size() - 1, "the start is the last of the ways of drawing the view")
	check(fast.level == Quality.START, "a headset starts at the cheapest view with every reach whole")
	check(_feed_until(fast, BUDGET * 0.3, 72 * 60, 0) == 0, "one with room climbs to the top")
	var tight := Quality.Governor.new(Quality.ladder.size() - 1, Quality.popping(), Quality.START, shares)
	check(_feed(tight, BUDGET * 0.7, 72 * 120) == Quality.START, "one whose frame would not hold the next rung's estimated cost stays at the start")
	var near := Quality.Governor.new(Quality.ladder.size() - 1, Quality.popping(), Quality.START, shares)
	near.step(BUDGET * 0.3, BUDGET, DT)
	check(near.cost(Quality.START, BUDGET) > BUDGET * Quality.Governor.UNMEASURED, "a larger swapchain's estimate is its share of the frame, not the flat guess")


func _a_flat_window_is_governed_to_its_own_pace() -> void:
	var terrain := Terrain.new()
	var flora := Flora.new(terrain, Ground.new())
	root.add_child(flora)
	var q := Quality.new(func() -> float: return Budget.FLAT_HZ, null, flora)
	root.add_child(q)
	q.view = SubViewport.new()
	var now := [0]
	q.clock = func() -> int: return now[0]
	var budget := 1000.0 / Budget.FLAT_HZ
	check(is_equal_approx(q.budget_ms, budget) and not q.held(), "the flat window holds a %.1f ms budget, got %.1f" % [budget, q.budget_ms])
	check(q.step() == Quality.START, "and starts where a headset does")
	var run := func(ms: float, seconds: float) -> void:
		for i in int(seconds * Budget.FLAT_HZ):
			now[0] += int(1e6 / Budget.FLAT_HZ)
			q.frame(ms + 0.001 * (i % 2), 1.0 / Budget.FLAT_HZ)
	run.call(budget * 0.7, Quality.WARMUP_S + 1.0)
	check(q.step() == Quality.START, "frames inside the budget hold the start through the warm-up: %d" % q.step())
	run.call(budget * 1.2, 2.0)
	var down := q.step()
	check(down > Quality.START, "frames over %.1f ms step it down: %d" % [budget, down])
	check(is_equal_approx(q.view.scaling_3d_scale, Quality.ladder[down].scale_3d * Quality.ladder[down].render_scale), "the view drawn at the step's scale")
	run.call(budget * 0.2, 120.0)
	check(q.step() < Quality.START, "frames well under it climb back past the start: %d" % q.step())
	check(is_equal_approx(q.view.scaling_3d_scale, Quality.ladder[q.step()].render_scale), "a swapchain rung draws the flat view at its share")
	q.view.free()
	q.free()
	flora.free()
	for hz: Vector2 in [Vector2(-1.0, 60.0), Vector2(60.0, 60.0), Vector2(120.0, 60.0), Vector2(144.0, 72.0), Vector2(75.0, 75.0), Vector2(90.0, 90.0), Vector2(50.0, 50.0)]:
		check(is_equal_approx(Main.shown_rate(hz.x), hz.y), "a %.0f Hz display holds frames to %.0f Hz, got %.1f" % [hz.x, hz.y, Main.shown_rate(hz.x)])


func _a_rung_no_knob_of_the_headset_tells_apart_is_passed_by() -> void:
	var idle := Quality.idle(false)
	check(idle.size() == 1 and Quality.ladder[idle[0]].foveation > Quality.ladder[idle[0] - 1].foveation, "without fixed foveation its rung changes nothing, got %s" % [idle])
	check(Quality.idle(true).is_empty(), "with it every rung changes something")
	var g := Quality.Governor.new(Quality.ladder.size() - 1, Quality.popping(), Quality.START, Quality.shares(false), idle)
	var seen := {}
	for i in 72 * 120:
		g.step(BUDGET * 0.3, BUDGET, DT)
		seen[g.level] = true
	check(not seen.has(idle[0]) and seen.has(0), "climbing to the top passes it by")
	for i in 72 * 10:
		g.step(BUDGET * 1.1, BUDGET, DT)
		seen[g.level] = true
	check(not seen.has(idle[0]), "and so does stepping down")


func _every_other_refresh_held_by_the_cpu_steps_nothing_down() -> void:
	var g := Quality.Governor.new(10)
	check(_feed_dt(g, BUDGET * 0.4, 36 * 5, DT * 2.0) == 0, "with the timer low the CPU held the frame, which no step fixes")


func _feed_dt(g: Quality.Governor, ms: float, frames: int, dt: float) -> int:
	for i in frames:
		g.step(ms, BUDGET, dt)
	return g.level


func _an_unsettled_step_is_not_followed_into_one_that_pops() -> void:
	var g := Quality.Governor.new(10, PackedInt32Array([3]))
	for i in 72 * 3:
		g.step(BUDGET * 1.5, BUDGET, DT, false)
	check(g.level == 3, "frames far over budget walk down to the pop and wait there while the knobs move, got %d" % g.level)
	_feed(g, BUDGET * 1.5, 2 + Quality.Governor.SETTLE_FRAMES)
	check(g.level > 3, "and once they arrive, step past it")
	g = Quality.Governor.new(10, PackedInt32Array([3]))
	_feed(g, BUDGET * 1.5, 36)
	check(g.level == 3, "a step down not yet averaged is not followed into a pop on single frames, got %d" % g.level)
	_feed(g, BUDGET * 1.5, 72)
	check(g.level > 3, "once its second is in, it is")


func _a_step_under_way_is_judged_only_by_frames_past_the_cliff() -> void:
	var g := Quality.Governor.new(10)
	for i in 72 * 3:
		g.step(BUDGET * (Quality.Governor.LINE + 0.05), BUDGET, DT, false)
	check(g.level == 0, "an average over the line while the knobs still move leaves the step alone")
	for i in 2:
		g.step(BUDGET * PAST_CLIFF, BUDGET, DT, false)
	check(g.level == 1, "frames past the cliff step down even so")
	_feed(g, BUDGET * 1.1, Quality.Governor.SETTLE_FRAMES)
	for i in 72 * 5:
		g.step(BUDGET * 0.1, BUDGET, DT, false)
	check(g.level == 1, "and a calm while the knobs still move does not step up")


func _a_pause_is_not_every_other_refresh() -> void:
	var g := Quality.Governor.new(10)
	_feed(g, BUDGET * 0.5, 72 * 2)
	g.step(BUDGET * 0.5, BUDGET, 2.0)
	check(_feed(g, BUDGET * 0.5, 72 * 2) == 0, "a two-second gap, as with the headset off the head, steps nothing down")


func _the_frames_after_a_stall_are_not_judged() -> void:
	var g := Quality.Governor.new(10, PackedInt32Array([0]), 1)
	_feed_until(g, BUDGET * 0.1, 72 * 70, 0)
	check(g.level == 0, "the governor climbs across the pop")
	_feed(g, BUDGET * 0.5, 72 * 2)
	g.step(BUDGET * 2.0, BUDGET, 0.5)
	_feed(g, BUDGET * 2.0, 2)
	check(_feed(g, BUDGET * UNDER_LINE, 72 * 2) == 0, "a half-second stall and the two heavy frames drawing what it built step nothing down")
	check(_feed(g, BUDGET * 1.1, 2 + Quality.Governor.SETTLE_FRAMES) == 1, "frames over budget after it still do")


## Measured on a Steam Frame as an avatar's file arrived, the timer averaging 7.3 ms of 13.9: one 104 ms gap took it from
## step 3 to 5, where it stayed.
func _a_stall_with_the_gpu_under_the_line_costs_no_lasting_step() -> void:
	var fell := {}
	for stall: float in [2.0, 3.0, 7.5]:
		for every: float in [1.0, 2.0]:
			for heavy: int in [2, 5, 6, 7]:
				var g := _governed_at(3)
				_feed_dt(g, BUDGET * 0.6, int(216 / every), DT * every)
				g.step(BUDGET * 1.1, BUDGET, DT * stall)
				_feed_dt(g, BUDGET * 1.1, heavy - 1, DT * every)
				var low := g.level
				var frames := 0
				while g.level > 3 and frames < 72 * 100:
					g.step(BUDGET * 0.3, BUDGET, DT)
					frames += 1
				fell[low > 3] = true
				check(frames <= 72 * 10, "a gap of %.1f periods and %d heavy frames %.0f periods apart take the step to %d, back after %.1f s" % [stall, heavy, every, low, frames * DT])
	check(fell.has(true), "some of them take a step to give back")
	var g := _governed_at(3)
	_feed_until(g, BUDGET * 0.3, 72 * 10, 1)
	_feed(g, BUDGET * 0.5, 72 * 11)
	var at := g.level
	g.step(BUDGET * 1.1, BUDGET, DT * 7.5)
	_feed(g, BUDGET * 1.1, 5)
	check(g.level > at, "a stall some seconds after a climb takes a step")
	check(_feed_until(g, BUDGET * 0.3, 72 * 10, at) == at, "and gives it back")
	g = Quality.Governor.new(10)
	for i in 2:
		_feed(g, BUDGET * 0.5, 72 * 4)
		_feed(g, BUDGET * 1.1, 2)
		check(g.level == 1 and _feed_until(g, BUDGET * 0.3, 72 * 10, 0) == 0, "and so does each of two, seconds apart, where the step back up does not pop")
	var moves := 0
	for i in 200:
		for f in 108:
			var was := g.level
			g.step(BUDGET * (1.1 if f < 2 else 0.3), BUDGET, DT)
			moves += int(g.level != was)
	check(moves <= 80, "two heavy frames every 1.5 s move the ladder %d times in 300 s" % moves)


func _an_uneven_low_rate_is_judged() -> void:
	for gaps: Array in [[2.0, 5.0], [2.0, 6.0], [2.0, 2.0, 5.0], [2.0, 2.0, 2.0, 2.0, 2.0, 2.0, 2.0, 2.0, 4.5]]:
		var g := Quality.Governor.new(10)
		_feed(g, BUDGET * 0.5, 72)
		for i in 900:
			g.step(BUDGET * 1.3, BUDGET, DT * gaps[i % gaps.size()])
		check(g.level == 10, "frames over budget at gaps of %s periods reach the bottom, not step %d" % [gaps, g.level])


## `heavy` seconds cost more than a frame down to the level under the last pop, where they hold the line.
func _a_load_that_comes_and_goes_does_not_flicker() -> void:
	for sticky: Array in [[0], [0, 1]]:
		for spell: Array in [[0.5, 3.5], [1.5, 3.5], [4.0, 3.5], [1.5, 8.0], [1.5, 28.0]]:
			var heavy: float = spell[0]
			var light: float = spell[1]
			var g := Quality.Governor.new(10, PackedInt32Array(sticky))
			_feed(g, BUDGET * 0.3, 72 * 2)
			var falls := 0
			for i in 15:
				for f in int(72 * (heavy + light)):
					var was := g.level
					g.step(BUDGET * (0.3 if f >= int(72 * heavy) else 1.1 if g.level < sticky.size() else 0.75), BUDGET, DT)
					falls += int(was == 0 and g.level > 0)
			check(falls <= 5, "fifteen looks of %.1f s at a heavy view, %.1f s apart, cross pops at %s %d times" % [heavy, light, sticky, falls])


func _a_climb_undone_at_once_keeps_its_cost() -> void:
	var g := Quality.Governor.new(10)
	_feed(g, BUDGET * 0.3, 72 * 3)
	var falls := 0
	for i in 72 * 120:
		var was := g.level
		g.step(BUDGET * (1.0 if g.level == 0 else 0.75), BUDGET, DT)
		falls += int(was == 0 and g.level > 0)
	check(falls <= 3, "a step that does not fit is tried %d times in two minutes" % falls)


## Measured on a Steam Frame with eight players' files arriving: 1.1 s after the climb back from one stall, another.
func _a_second_stall_soon_after_the_climb_gives_its_step_back_too() -> void:
	var g := _governed_at(3)
	_feed(g, BUDGET * 0.6, 72 * 2)
	for stall in 2:
		g.step(BUDGET * 0.82, BUDGET, DT * 2.0)
		_feed(g, BUDGET * 0.82, 1)
		check(g.level > 3, "stall %d takes a step" % stall)
		check(_feed_until(g, BUDGET * 0.3, 72 * 10, 3) == 3, "and it is back within 10 s, not at step %d" % g.level)
		_feed(g, BUDGET * 0.6, 79)


## Measured on a Steam Frame: a file dressing, and the next one read, stalled frames 5 to 27 s apart, and the fourth step
## down lasted 58 s.
func _every_stall_of_a_file_arriving_gives_its_steps_back() -> void:
	var g := _governed_at(0)
	_feed(g, BUDGET * 0.785, 72 * 12)
	for stall in 2 * (1 + Quality.Governor.SPIKES):
		_feed_dt(g, BUDGET * 0.9, 2, DT * 2.0)
		check(g.level == 3, "stall %d takes it to step 3, not %d" % [stall, g.level])
		var frames := 0
		while g.level > 0 and frames < 72 * 60:
			g.step(BUDGET * (0.44 if g.level == 3 else 0.53), BUDGET, DT)
			frames += 1
		check(frames <= 72 * 10, "and all is back within 10 s, not %.1f" % [frames * DT])
		# One held for a while ends the row: the next file is another.
		_feed(g, BUDGET * 0.785, 72 * (25 if stall == Quality.Governor.SPIKES else 2))


## Measured on a Steam Frame: after a stall the runtime held every other refresh for three seconds, the GPU under the line.
func _refreshes_the_runtime_holds_after_a_stall_keep_no_step() -> void:
	var g := _governed_at(1)
	_feed(g, BUDGET * 0.59, 72 * 12)
	_feed(g, BUDGET * 0.93, 2)
	check(g.level == 3, "a stall takes a step, to 3, not %d" % g.level)
	for i in 36 * 5:
		g.step(BUDGET * 0.61, BUDGET, DT * 2.0)
	check(g.level == 3, "none is climbed while every other refresh is held, to %d" % g.level)
	check(_feed_until(g, BUDGET * 0.5, 72 * 5, 1) == 1, "and it is back within 5 s of their end, not at step %d" % g.level)
	g = _governed_at(1)
	_feed(g, BUDGET * 0.59, 72 * 12)
	check(not g.recovering(), "with no stall there is nothing to get over")
	_feed(g, BUDGET * 0.93, 2)
	for i in 36 * 5:
		g.step(BUDGET * 0.75, BUDGET, DT * 2.0)
	check(g._spiked_from == 1 and g.recovering(), "refreshes held with no room for the way back leave it")
	check(g._spikes == 2, "and count as two spikes, not %d" % g._spikes)
	g.let_in_file()
	check(g.recovering(), "a file let in meanwhile does not end it")
	g.give_way(INF, 5)
	check(g.level > 3 and not g.recovering(), "a step given for a file is none to get over")
	g = _governed_at(1)
	_feed(g, BUDGET * 0.59, 72 * 12)
	_feed(g, BUDGET * 0.93, 2)
	for i in 36 * 5:
		g.step(BUDGET * 0.75, BUDGET, DT * 2.0)
	for i in 36 * 6:
		g.step(BUDGET * 0.75, BUDGET, DT * 2.0)
	check(g._spiked_from == 1 and not g.recovering(), "though files wait no longer than it is to take")
	check(_feed_until(g, BUDGET * 0.5, 72 * 10, 1) == 1 and not g.recovering(), "the step is back within 10 s, not %d" % g.level)



## Measured on a Steam Frame: one late frame halved the rate for 6 s, and its GPU, at a lower clock, read 9.4 ms with two
## frames in five at 12.1 whatever the step. The ladder went from 5 to 15 on them, and stood there for half a minute.
func _a_stall_that_halves_the_rate_takes_few_moves_and_gives_them_back() -> void:
	const PERIOD := 1000.0 / 72.0
	var g := _governed_at(5)
	for i in 72 * 23:
		g.step(9.4, PERIOD, DT)
	check(g.level == 5, "the view fits step 5, not %d" % g.level)
	for i in 36 * 6:
		g.step(12.1 if i % 5 < 2 else 9.4, PERIOD, DT * 2.0)
	check(g.level in [7, 8, 9], "six seconds of held refreshes take two moves, not to %d" % g.level)
	check(_feed_until(g, 8.6, 720, 5, PERIOD) == 5, "and step 5 is back within 10 s, not %d" % g.level)
	# Covered between two spells, the second's first move waits for nothing.
	for i in 36 * 5:
		g.step(12.1 if i % 5 < 2 else 9.4, PERIOD, DT * 2.0)
	for i in 72:
		g.step(9.4, PERIOD, DT, true, false)
	var at := g.level
	for i in 36:
		g.step(13.2, PERIOD, DT * 2.0)
	check(g.level > at, "a spell after a pause takes its step at once: %d from %d" % [g.level, at])
	# In no order, as recorded, whatever the step.
	var dearest := 0
	for seed_ in 20:
		var random := RandomNumberGenerator.new()
		random.seed = seed_
		g = _governed_at(5)
		_feed_until(g, 9.4, 72 * 23, -1, PERIOD)
		for i in 36 * 6:
			g.step(12.1 if random.randf() < 0.4 else 9.4, PERIOD, DT * 2.0)
		dearest = maxi(dearest, g.level)
	check(dearest <= 9, "in whatever order the dear ones come, to %d" % dearest)
	# A hitch of the main thread now and then lets no more be taken.
	for seed_ in 20:
		var random := RandomNumberGenerator.new()
		random.seed = seed_
		g = _governed_at(5)
		_feed_until(g, 9.4, 72 * 23, -1, PERIOD)
		for i in 36 * 6:
			g.step(12.1 if random.randf() < 0.4 else 9.4, PERIOD, 0.13 if i % 54 == 53 else DT * 2.0)
		dearest = maxi(dearest, g.level)
		check(_feed_until(g, 8.6, 720, 5, PERIOD) == 5, "a spell with hitches in it is climbed back within 10 s, not to %d" % g.level)
	check(dearest <= 11, "with hitches among them, to %d" % dearest)
	# A second spell soon after the first is climbed back as soon.
	g = _governed_at(1)
	# A view of 7 ms at the top, less at each step down by what that leaves out.
	var view := func() -> float:
		var reads := 7.0
		for i in g.level:
			reads /= 1.0 + g._share(i, i + 1)
		return reads
	for i in 72 * 60:
		g.step(view.call(), PERIOD, DT)
	check(g.level == 0, "the view fits the top, not step %d" % g.level)
	for spell in 3:
		if spell == 2:
			for i in 72 * 60:
				g.step(view.call(), PERIOD, DT)
		for i in 36 * 5:
			g.step(13.2, PERIOD, DT * 2.0)
		var under := g.level
		for i in 72 * 10:
			g.step(view.call(), PERIOD, DT)
		check(under > 1 and g.level == 0, "spell %d, to step %d, is climbed back within 10 s, not to %d" % [spell, under, g.level])
	g = _governed_at(5)
	_feed_until(g, 9.4, 72 * 23, -1, PERIOD)
	# Its clock lower still, every frame reads dear: the ladder goes on down, and comes back at once.
	for i in 36 * 4:
		g.step(13.2, PERIOD, DT * 2.0)
	check(g.level > 7, "a median past the line goes on down, to %d" % g.level)
	check(_feed_until(g, 5.5, 720, 5, PERIOD) == 5, "and the step it fell from is back within 10 s, not %d" % g.level)
	g = _governed_at(5)
	for i in 72 * 23:
		g.step(9.4, PERIOD, DT)
	for i in 36 * 3:
		g.step(PERIOD * 1.3 * pow(0.93, g.level - 5), PERIOD, DT * 2.0)
	check(g.level > 7, "a view past the refresh is stepped down for as before, to %d" % g.level)
	# Held on past a spike's length, and too dear for the way back meanwhile.
	g = _governed_at(5)
	for i in 72 * 23:
		g.step(9.4, PERIOD, DT)
	for i in 36 * 4:
		g.step(13.2, PERIOD, DT * 2.0)
	var fell := g.level
	for i in 36 * 8:
		g.step(10.6, PERIOD, DT * 2.0)
	check(g.level == fell and g.recovering() == (g._since_down < Quality.Governor.RECOVERY_SECONDS), "refreshes held on take no more, to %d from %d" % [g.level, fell])
	check(_feed_until(g, 5.5, 720, 5, PERIOD) == 5, "and once they are made again step 5 is back within 10 s, not %d" % g.level)
	check(not g.recovering(), "with nothing left to get over")
	# Two frames in five or in seven past the refresh miss it for ever, though most read under the line.
	g = _governed_at(5)
	for i in 72 * 23:
		g.step(9.4, PERIOD, DT)
	for i in 36 * 20:
		g.step((16.0 if i % 5 < 2 else 9.4) * pow(0.97, g.level - 5), PERIOD, DT * 2.0)
	check(g.level > 7, "load that keeps the refreshes held is stepped down for, to %d" % g.level)
	g = _governed_at(5)
	_feed_until(g, 9.4, 72 * 23, -1, PERIOD)
	var reached := 0
	for i in 36 * 10:
		reached = maxi(reached, g.level)
		g.step((13.9 if i % 7 < 2 else 9.2) * pow(0.96, g.level - 5), PERIOD, DT * 2.0)
	check(reached >= 10, "though its average is under the line, to where it makes them, %d" % reached)
	# A climb of several undone lengthens the wait of its last step alone.
	g = _governed_at(0)
	_feed(g, BUDGET * 0.59, 72 * 12)
	_feed(g, BUDGET * 1.4, 4)
	at = g.level
	check(at > 1 and _feed_until(g, BUDGET * 0.3, 72 * 10, 0) == 0, "a stall's steps, to %d, are climbed back in one" % at)
	_feed(g, BUDGET * 0.59, 72)
	var needed := g._calm_needed.duplicate()
	_feed(g, BUDGET * 1.4, 4)
	check(g._calm_needed[0] > needed[0] and g._calm_needed[1] == needed[1], "undone, only the last waits longer: %s, %s before" % [g._calm_needed, needed])


## Measured on a Steam Frame: 0.12 s of 20 ms frames after a climb priced its step at five times its frame, for the session.
func _a_climb_undone_at_once_does_not_price_its_step_by_the_stall() -> void:
	var part := PackedFloat32Array([1.0])
	for share in Quality.shares(false):
		part.append(part[-1] / (1.0 + share))
	for from: int in [3, 1]:
		for stalls: int in [1, 2]:
			var g := _governed_at(from)
			var to := g.up(from)
			var load := 0.55 / part[to]
			for stall in stalls:
				while g.level != to:
					g.step(BUDGET * load * part[g.level], BUDGET, DT)
				for i in 9:
					g.step(BUDGET * 1.46, BUDGET, DT)
				check(g.level > to, "stall %d undoes the climb to %d" % [stall, to])
			var at := 0.0
			while g.level > to and at < 100.0:
				g.step(BUDGET * load * part[g.level], BUDGET, DT)
				at += DT
			check(at < 10.0, "undone %d times, step %d is back after %.1f s" % [stalls, to, at])
	for from: int in [1, 3]:
		var g := _governed_at(from)
		var to := g.up(from)
		var falls := 0
		for i in 72 * 600:
			var was := g.level
			g.step(BUDGET * (0.95 if g.level <= to else 0.56 * part[g.level] / part[from]), BUDGET, DT)
			falls += int(was == to and g.level > to)
		check(falls in range(1, 15), "a step dearer than its share that never fits, up from %d, is tried %d times in ten minutes" % [from, falls])


## Measured on a Steam Frame: a file let in 0.4 s before a climb, and later a spike's frames before a step down, priced
## a step of 0.17 to 0.21 at 0.25, so two phases that fit it at 10.2 ms of 11.1 stood under it.
func _a_step_is_priced_without_the_file_or_the_spike_beside_it() -> void:
	var g := _governed_at(3)
	_feed(g, BUDGET * 0.577, int(72 * 2.7))
	g.let_in_file()
	var frames := 0
	while g.level > 1 and frames < 72 * 3:
		g.step(BUDGET * 0.616, BUDGET, DT)
		frames += 1
	check(g.level == 1 and frames > 18, "the climb comes as the file does, not step %d after %d frames" % [g.level, frames])
	_feed(g, BUDGET * 0.616 * 1.19, 72 * 3)
	check(g._cost[3] < 0.2, "the step is priced without the file: %.3f" % g._cost[3])
	_feed(g, BUDGET * 0.616 * 1.19, 72 * 12)
	_feed(g, BUDGET * 0.942, 2)
	check(g.level == 3, "a spike takes the step, not to %d" % g.level)
	check(_feed_until(g, BUDGET * 0.659, 72 * 10, 1) == 1, "which a dearer view under the line gives back within 10 s, priced at %.3f" % g._cost[3])


## Measured on a Steam Frame: a stall 0.2 s after the climb from 1 to 0 took the ladder to 3 and priced the step from 3 at
## 0.245, not its 0.19, so a turn to a dearer view minutes later stood at step 3 for want of 0.06 ms.
func _a_stall_as_a_step_is_climbed_to_prices_none_under_it() -> void:
	var g := _governed_at(1)
	_feed_until(g, BUDGET * 0.528, 72 * 10, 0)
	_feed(g, BUDGET * 0.812, 14)
	_feed_dt(g, BUDGET * 0.87, 2, DT * 2.0)
	check(g.level == 3, "the stall takes the step, not to %d" % g.level)
	for i in 72 * 11:
		g.step(BUDGET * [0.72, 0.528, 0.444, 0.444][g.level], BUDGET, DT)
	check(g.level == 0 and g._cost[3] < 0.2, "the climb back prices the step under it: %.3f at step %d" % [g._cost[3], g.level])
	_feed(g, BUDGET * 0.72, 72 * 60)
	_feed_dt(g, BUDGET * 0.93, 2, DT * 2.0)
	check(g.level == 3, "a turn's spike takes the step, not to %d" % g.level)
	check(_feed_until(g, BUDGET * 0.659, 72 * 10, 1) == 1, "a view it fits gives the step back within 10 s, not step %d" % g.level)


## Measured on a Steam Frame: a turn's 12.8 ms frames went on past the step down, so a second later the average still read
## no lower than before it, and a view of 8.6 ms, 10.4 a step up, stood at step 3.
func _a_spike_that_outlasts_its_step_down_is_no_load_that_stays() -> void:
	for spike: int in [2, 8, 14, 20]:
		var g := _governed_at(1)
		_feed(g, BUDGET * 0.698, 72 * 30)
		_feed_until(g, BUDGET * 0.92, 5, 3)
		check(g.level == 3, "the turn takes the step, not to %d" % g.level)
		_feed_dt(g, BUDGET * 0.92, spike, DT * 2.0)
		check(_feed_until(g, BUDGET * 0.615, 72 * 10, 1) == 1, "%d frames on, the step is back within 10 s, not %d" % [spike, g.level])


func _a_load_that_comes_and_goes_is_not_climbed_after_at_each_lull() -> void:
	var g := _governed_at(1)
	var part := PackedFloat32Array([1.0])
	for share in Quality.shares(false):
		part.append(part[-1] / (1.0 + share))
	var falls := 0
	for i in 72 * 300:
		var at := i * DT
		var heavy := at > 12.0 and fmod(at - 12.0, 1.7) < 0.68
		var was := g.level
		g.step(BUDGET * part[g.level] / part[1] * (0.95 if heavy else 0.6), BUDGET, DT)
		falls += int(g.level > was)
	check(falls in range(1, 5), "a load past the line for 0.7 s of every 1.7 takes the step down %d times in 300 s" % falls)


## Measured on a Steam Frame: a file priced off the view as step 1 was climbed to held every other refresh, and step 1 read
## 11.6 ms for 8.6. A view of 8.2 ms at step 3 then waited out 64 s for the price from that.
func _a_step_priced_with_refreshes_held_is_priced_again_at_the_full_rate() -> void:
	var g := _governed_at(1)
	_feed(g, BUDGET * 0.61, 72 * 20)
	_feed_dt(g, BUDGET * 0.87, 3, DT * 2.0)
	check(_feed_until(g, BUDGET * 0.52, 72 * 10, 1) == 1, "a stall's step is back, not %d" % g.level)
	_feed_dt(g, BUDGET * 0.835, 3 + Quality.Governor.SETTLE_FRAMES, DT * 2.0)
	check(g.level == 3, "refreshes held take it again, not to %d" % g.level)
	_feed(g, BUDGET * 0.52, 72 * 2)
	check(g._cost[3] > 0.4, "priced as far past its share as any, at %.3f" % g._cost[3])
	check(_feed_until(g, BUDGET * 0.52, 72 * 20, 1) == 1, "and it is climbed again, not %d" % g.level)
	_feed(g, BUDGET * 0.615, 72 * 2)
	check(g._cost[3] < 0.25, "at the full rate it is priced afresh, not at %.3f" % g._cost[3])
	_feed_dt(g, BUDGET * 0.87, 3, DT * 2.0)
	check(g.level == 3, "a third stall takes it, not to %d" % g.level)
	g.let_in_file()
	check(_feed_until(g, BUDGET * 0.588, 72 * 20, 1) == 1, "a dearer view it fits gives it back, not %d" % g.level)

	g = _governed_at(3)
	_feed_until(g, BUDGET * 0.5, 72 * 10, 1)
	_feed(g, BUDGET * 0.68, 72 * 20)
	check(g._cost[3] > 0.34 and g._cost[3] < 0.38, "a dear view prices the step at the full rate, at %.3f" % g._cost[3])
	_feed_dt(g, BUDGET * 0.87, 3, DT * 2.0)
	check(_feed_until(g, BUDGET * 0.5, 72 * 20, 1) == 1, "a stall's step is back, not %d" % g.level)
	_feed_dt(g, BUDGET * 0.88, 3 + Quality.Governor.SETTLE_FRAMES, DT * 2.0)
	_feed(g, BUDGET * 0.5, 72 * 2)
	check(g._cost[3] > 0.4, "refreshes held price it dearer, at %.3f" % g._cost[3])
	check(_feed_until(g, BUDGET * 0.5, 72 * 30, 1) == 1, "climbed again, not %d" % g.level)
	_feed_dt(g, BUDGET * 0.6, 72, DT * 2.0)
	check(g._cost[3] > 0.4, "a climb read with refreshes held lowers no price, at %.3f" % g._cost[3])
	_feed_dt(g, BUDGET * 0.87, 3, DT * 2.0)
	check(_feed_until(g, BUDGET * 0.5, 72 * 90, 1) == 1, "climbed once more, not %d" % g.level)
	_feed(g, BUDGET * 0.6, 72 * 2)
	check(g._cost[3] > 0.34 and g._cost[3] < 0.38, "an easy view leaves the dear one's price, at %.3f" % g._cost[3])


func _refreshes_held_through_a_load_past_the_line_leave_no_quick_way_back() -> void:
	var g := _governed_at(0)
	var part := PackedFloat32Array([1.0])
	for share in Quality.shares(false):
		part.append(part[-1] / (1.0 + share))
	var falls := 0
	var at := 0.0
	while at < 300.0:
		var heavy := at > 12.0 and fmod(at - 12.0, 20.0) < 4.0
		var was := g.level
		g.step(BUDGET * part[g.level] * (1.01 if heavy else 0.59), BUDGET, DT * (2.0 if heavy else 1.0))
		falls += int(was == 0 and g.level > 0)
		at += DT * (2.0 if heavy else 1.0)
	check(falls in range(1, 8), "fifteen spells of 4 s past the line, refreshes held, take step 0 down %d times" % falls)


## Measured on a Steam Frame: a stall on the way back from another's took step 1 for the minute, as step 0 no longer fitted.
func _a_stall_on_the_way_back_from_another_keeps_the_step_it_took() -> void:
	var g := _governed_at(0)
	var draw := func(seconds: float, share: float) -> void:
		for i in int(72 * seconds):
			g.step(BUDGET * share * [1.0, 0.66, 0.54, 0.54][g.level], BUDGET, DT)
	draw.call(12.0, 0.77)
	_feed(g, BUDGET * 1.1, 2)
	_feed_until(g, BUDGET * 0.77 * 0.54, 72 * 10, 1)
	check(g.level == 1, "a stall's first step back is to 1, not %d" % g.level)
	g.let_in_file()
	draw.call(1.5, 0.9)
	g.step(BUDGET * 0.82, BUDGET, DT * 2.0)
	_feed(g, BUDGET * 0.82, 1)
	check(g.level == 3, "a stall there takes the ladder to 3, not %d" % g.level)
	draw.call(10.0, 1.12)
	check(g.level == 1, "and step 1 is back within 10 s, not %d" % g.level)


## Measured on a Steam Frame turned to a dearer view that fits its step: the turn's first frames took a step for 64 s.
func _a_turn_to_a_dearer_view_that_fits_gives_its_step_back() -> void:
	for view: Array in [[0.76, 1], [0.85, 3]]:
		var g := _governed_at(1)
		var draw := func(seconds: float, share: float) -> void:
			for i in int(72 * seconds):
				g.step(BUDGET * share * (1.0 if g.level <= 1 else 0.81), BUDGET, DT)
		draw.call(12.0, 0.59)
		_feed(g, BUDGET * 0.93, 2)
		check(g.level > 1, "a turn's first frames take a step, not staying at %d" % g.level)
		draw.call(10.0, view[0])
		check(g.level == view[1], "a view at %.2f of the period a step up is drawn at step %d within 10 s, not %d" % [view[0], view[1], g.level])
	for look: Array in [[1, 1.5, 0.95], [0, 3.0, 1.1]]:
		var g := _governed_at(look[0])
		var falls := 0
		var down := 0.0
		var longest := 0.0
		for i in 72 * 30 * 15:
			var was := g.level
			var looking: bool = i % (72 * 30) < 72 * float(look[1])
			g.step(BUDGET * (look[2] if looking else 0.59) * (1.0 if g.level == look[0] else 0.74 if g.level < 3 else 0.6 if look[0] == 0 else 0.81), BUDGET, DT * (2.0 if looking and g.level == look[0] else 1.0))
			falls += int(was == look[0] and g.level > was)
			down = down + DT if g.level > look[0] else 0.0
			longest = maxf(longest, down)
		check(falls in range(1, 20) and longest < Quality.Governor.RECOVERY_SECONDS + float(look[1]), "fifteen looks of %.1f s at a view past the line, 28 s apart, take step %d down %d times, for %.1f s at most" % [look[1], look[0], falls, longest])


func _load_that_comes_and_goes_waits_the_longest_calm() -> void:
	var g := _governed_at(0)
	var held := func(seconds: int, light: float, heavy: float) -> int:
		for i in 72 * seconds:
			g.step(BUDGET * (heavy if i / 108 % 2 == 0 else light) * (1.0 if g.level == 0 else 0.73 if g.level == 1 else 0.6), BUDGET, DT)
		return g.level
	held.call(12, 0.72, 0.72)
	check(held.call(20, 0.6, 1.2) == 3, "load every other second and a half takes it to step 3, not %d" % g.level)
	check(held.call(40, 0.6, 0.6) == 3, "and 40 s of calm leave it there, not at %d" % g.level)


func _a_stall_every_few_seconds_gives_each_step_back_in_time() -> void:
	var g := _governed_at(0)
	var down := 0.0
	var longest := 0.0
	var falls := 0
	for i in 72 * 900:
		var stalled := i % (72 * 13) < 4 and i > 72 * 5
		var was := g.level
		g.step(BUDGET * (1.1 if stalled else 0.72) * (1.0 if g.level == 0 else 0.68 if g.level == 1 else 0.56), BUDGET, DT)
		falls += int(was == 0 and g.level > 0)
		down = down + DT if g.level > 0 else 0.0
		longest = maxf(longest, down)
	check(falls > 60 and longest < Quality.Governor.RECOVERY_SECONDS, "a stall every 13 s for 15 minutes takes a step %d times, for %.1f s at most" % [falls, longest])


## Measured on a Steam Frame: step 3 read 1.18 times step 4, which its share puts at 1.38. By that, a view of 9.1 ms at step 4,
## 10.8 at step 3 under a line of 11.1, stood there for 75 s.
func _the_way_back_is_priced_by_the_frames_either_side_of_the_stall() -> void:
	const PERIOD := 1000.0 / 72.0
	var g := _governed_at(3)
	var draw := func(seconds: float, at_3: float) -> void:
		for i in int(72 * seconds):
			g.step(at_3 * [1.3, 1.15, 1.15, 1.0, 1.0 / 1.18, 1.0 / 1.4][g.level], PERIOD, DT)
	draw.call(6.0, 10.3)
	for i in 3:
		g.step(13.0, PERIOD, DT * 2.0)
	check(g.level == 5, "a stall takes the ladder from 3 to 5, not %d" % g.level)
	draw.call(4.0, 10.3)
	g.let_in_file()
	draw.call(6.0, 10.8)
	check(g.level == 3, "and a view that fits step 3 by its own frames has it back within 10 s, not %d" % g.level)
	check(absf(g.rise - 10.8 * (1.0 - 1.0 / 1.4)) < 0.5, "which takes %.2f ms of a file's room" % g.rise)
	check(g.spell == null and g.spell_over != null and g.spell_over.seconds < 10.0, "which the fall's record says")


## Measured on a Steam Frame: files let in once a stall was over left its step no room, and then the view turned away from them.
func _load_that_came_after_a_stall_ends_no_quick_way_back() -> void:
	var g := _governed_at(0)
	for stall in 2:
		_feed_until(g, BUDGET * 0.46, 72 * 10, 0)
		_feed(g, BUDGET * 0.72, 72 * (12 if stall == 0 else 3))
		_feed_dt(g, BUDGET * 0.95, 3, DT * 2.0)
	var low := g.level
	check(low > 0, "a stall takes a step")
	_feed(g, BUDGET * 0.46, 72 * 4)
	check(g.level == low, "a second one's waits longer, not climbed to %d" % g.level)
	_feed(g, BUDGET * 0.75, 72 * 20)
	check(g.level == low and g._spiked_from == 0, "load that leaves no room holds the step, not climbed to %d" % g.level)
	check(g.spell.waited[0] < Quality.Governor.RECOVERY_SECONDS and g.spell.reads[0] > BUDGET * Quality.Governor.LINE, "and is no time it was down for want of: %s" % g.spell.to_json())
	check(_feed_until(g, BUDGET * 0.46, 72 * 10, 0) == 0, "once it goes the step is back within 10 s, not %d" % g.level)


## Measured on a Steam Frame: a file came in as the ladder was back at step 1, the view stood dearer for two minutes, and once
## it did not, step 1 waited 35 s more at 9.9 ms, for the longest calm and for files measured off the view.
func _a_way_back_given_up_is_taken_up_again() -> void:
	const PERIOD := 1000.0 / 72.0
	for files: bool in [false, true]:
		var g := _governed_at(0)
		var draw := func(seconds: float, at_3: float) -> void:
			for i in int(72 * seconds):
				if files and not g.owes():
					g.stay()
				g.step(at_3 * [1.57, 1.18, 1.18, 1.0, 1.0 / 1.18, 1.0 / 1.4][g.level], PERIOD, DT)
		draw.call(6.0, 5.9)
		for i in 3:
			g.step(13.0, PERIOD, DT * 2.0)
		draw.call(3.0, 5.9)
		for i in 72 * 10:
			if g.level == 1:
				break
			draw.call(DT * 1.01, 7.5)
		check(g.level == 1, "a view step 0 does not hold is back at step 1, not %d" % g.level)
		for i in 3:
			g.step(14.5, PERIOD, DT * 2.0)
		draw.call(40.0, 9.9)
		for i in 72 * 20:
			g.step((11.0 if i % 36 < 3 else 7.6) / 1.18, PERIOD, DT)
		check(not g.owes(), "load that comes and goes twice a second is not climbed after, though it averages under the line")
		draw.call(5.0, 9.9)
		var low := g.level
		check(low >= 3 and not g.owes(), "load that stays ends the way back, at %d" % low)
		draw.call(Quality.Governor.RECOVERY_SECONDS, 8.4)
		check(g.level == 1, "once it goes step 1 is back within 10 s with files measured %s, not %d" % [files, g.level])


## The fall's price, a step's own last second over the dearer view's under it, says the step fits. Measured on a Steam Frame:
## step 3 averaged 11.1 ms of an 11.1 ms line with frames of 12.1, and was climbed to and fallen from every 6 s.
func _a_step_that_does_not_hold_is_not_climbed_to_for_ever() -> void:
	# What step 3, 4 and 5 read, how often two frames in a row read a tenth more, whether a frame past the cliff misses.
	for view: Array in [[0.95, 0.69, 0.6, 0, false], [0.84, 0.73, 0.69, 0, true], [0.95, 0.73, 0.69, 0, true], [0.797, 0.65, 0.6, 100, false], [0.797, 0.65, 0.6, 30, true]]:
		var g := Quality.Governor.new(Quality.ladder.size() - 1, Quality.popping(), 3, Quality.shares(false), Quality.idle(false))
		_feed(g, BUDGET * 0.76, 72 * 12)
		var draw := func(i: int, cheaper: float) -> void:
			var ms: float = BUDGET * (view[0] if g.level <= 3 else view[1] if g.level == 4 else view[2]) * cheaper
			if view[3] > 0 and i % int(view[3]) < 2:
				ms *= 1.1
			g.step(ms, BUDGET, DT * (2.0 if view[4] and ms > BUDGET * Quality.Governor.CLIFF or view[4] and view[3] == 0 and g.level <= 3 and cheaper == 1.0 else 1.0))
		var falls := 0
		for i in 72 * 300:
			var was := g.level
			draw.call(i, 1.0)
			falls += int(was <= 3 and g.level > 3)
		check(falls in range(1, 10), "a view of %s takes step 3 %d times in 300 s" % [view, falls])
		var frames := 0
		while g.level > 3 and frames < 72 * 60:
			draw.call(frames, 0.75)
			frames += 1
		check(frames < 72 * 10, "and once it is cheaper it is back after %.1f s: %s" % [frames * DT, view])


func _a_fall_past_steps_without_a_share_is_split_among_them() -> void:
	var g := Quality.Governor.new(10, PackedInt32Array(), 0, PackedFloat32Array([0.0, 0.2]))
	_feed(g, BUDGET * 0.7, 72 * 3)
	g._move(4)
	_feed(g, BUDGET * 0.5, 72 * 3)
	check(absf(g._reads_back(0) - BUDGET * 0.7) < 0.01, "the fall is priced whole, %.2f ms" % g._reads_back(0))
	check(g._steady_cost[1] > Quality.Governor.UNMEASURED and g._steady_cost[1] < g._steady_cost[2] and is_equal_approx(g._steady_cost[1], g._steady_cost[4]), "each step has a part of it: %s" % g._steady_cost)


func _a_step_given_to_a_file_is_not_owed() -> void:
	var g := _governed_at(0)
	_feed(g, BUDGET * 0.7, 72 * 3)
	g.give_way(1.0, Quality.for_files)
	check(g.level > 0 and not g.owes(), "a file measured keeps the step given to it")
	_feed(g, BUDGET * 0.5, 36)
	_feed(g, BUDGET * 1.1, 3)
	check(g.owes(), "a stall's goes before the file")


## Measured on a Steam Frame: a file came into view as step 3 was taken, so that no frames priced it, and by its share step 3
## waited 144 s, 35 of them at 6.8 ms.
func _a_step_no_move_priced_is_given_back() -> void:
	var g := Quality.Governor.new(Quality.ladder.size() - 1, Quality.popping(), 3, Quality.shares(true), Quality.idle(true))
	var draw := func(seconds: float, at_4: float) -> void:
		for i in int(72 * seconds):
			if not g.owes():
				g.stay()
			g.step(at_4 * (1.18 if g.level <= 3 else 1.0 if g.level == 4 else 0.89), BUDGET, DT)
	_feed(g, BUDGET * 0.76, 72 * 12)
	_feed(g, BUDGET * 0.9, 2)
	check(g.level == 4, "a file's first frames take step 3, not to %d" % g.level)
	draw.call(60.0, BUDGET * 0.75)
	check(g.level == 4 and g.spell.reckoned.has(3) and g.spell.waited[3] < 10.0, "a view it does not fit holds it: %s" % g.spell.to_json())
	draw.call(Quality.Governor.RECOVERY_SECONDS, BUDGET * 0.65)
	check(g.level == 3, "one it does has it back within 10 s, not %d" % g.level)


func _stalls_after_each_climb_keep_no_step_down() -> void:
	for gap: float in [0.3, 1.5, 3.0]:
		for calm: float in [0.7, 0.75]:
			var g := Quality.Governor.new(Quality.ladder.size() - 1, Quality.popping(), 3, Quality.shares(false), Quality.idle(false))
			var draw := func() -> void:
				g.step(BUDGET * calm * pow(1.2, 3 - g.level), BUDGET, DT)
			for i in 72 * 12:
				draw.call()
			for stall in 4:
				for i in 5:
					g.step(BUDGET * 1.1, BUDGET, DT)
				var at := 0.0
				while g.level > 3 and at < 30.0:
					draw.call()
					at += DT
				check(at < 10.0, "stall %d, %.1f s after the climb, at %.2f of the period, is given back after %.1f s" % [stall + 1, gap, calm, at])
				for i in int(72 * gap):
					draw.call()


## Measured on a Steam Frame: step 3 held 11.05 ms of an 11.11 ms line for whole phases, and frames of 12.1 with no refresh
## missed took it six times in 40 s.
func _a_jitter_takes_no_step_from_twice() -> void:
	const PERIOD := 1000.0 / 72.0
	var g := Quality.Governor.new(Quality.ladder.size() - 1, Quality.popping(), 3, Quality.shares(false), Quality.idle(false))
	var falls := 0
	for i in 72 * 60:
		var was := g.level
		var at_3 := 12.1 if i > 72 * 10 and i % 150 < 2 else 10.95
		g.step(at_3 / (1.0 if g.level <= 3 else 1.21 if g.level == 4 else 1.4), PERIOD, DT)
		falls += int(g.level > was)
	check(falls == 1 or falls == 2, "frames that jitter past the cliff take step 3 %d times in 50 s" % falls)
	_feed_dt(g, 12.5, 3, DT * 2.0)
	check(g.level > 3, "a missed refresh still does")


func _a_fall_counts_each_steps_longest_wait() -> void:
	var s := Quality.Spell.new(1, 2, "")
	var wait := func(tenths: int, reads: Dictionary) -> void:
		for i in tenths:
			s.wait(0.1, "", 10.0, reads)
	s.fell([4, 3] as Array[int], 5)
	wait.call(30, {})
	wait.call(5, {3: 11.0})
	wait.call(1, {3: 9.0})
	wait.call(7, {3: 11.0})
	check(s._room[3] > 4.2, "no room for less than a second ends no wait: %s" % s.to_json())
	wait.call(5, {3: 11.0})
	check(s._room[3] < 0.4 and s.waited[3] > 4.2, "for a second it does, and the longest stays: %s" % s.to_json())
	s.climbed(4)
	check(s.down() == [3], "back at 4 only step 3 is down: %s" % [s.down()])
	s.fell([4] as Array[int], 5)
	wait.call(1, {})
	check(s.waited[4] > 4.2 and s.lowest == 5, "a step taken again keeps its longest wait: %s" % s.to_json())


func _what_holds_a_step_down_is_said() -> void:
	var g := _governed_at(1)
	_feed(g, BUDGET * 0.6, 72 * 12)
	check(g.spell == null, "nothing is down")
	_feed(g, BUDGET * 0.93, 2)
	check(g.spell.down() == [1] and g.spell.from == 1, "a stall has step 1 down: %s" % g.spell.to_json())
	_feed_dt(g, BUDGET * 0.6, 36, DT * 2.0)
	for i in 72:
		g.stay()
		g.step(BUDGET * 0.5, BUDGET, DT)
	for i in 36:
		g.try_file(BUDGET, DT)
	for i in 72:
		g.step(BUDGET * 0.5, BUDGET, DT, true, false)
	var held := g.spell.held
	check(held["a file measured"] > 0.5 and is_equal_approx(held["a file tried in view"], 0.5) and held["nothing in view"] > 0.9, "by each thing in turn: %s" % [held])
	check(is_equal_approx(held.values().reduce(func(a: float, b: float) -> float: return a + b), g.spell.seconds), "which add up to all of it")
	_feed_until(g, BUDGET * 0.5, 72 * 10, 1)
	check(g.spell == null and g.spell_over.down().is_empty() and g.spell_over.waited[1] > 3.0, "until it is back: %s" % g.spell_over.said())
	g = _governed_at(1)
	_feed(g, BUDGET * 0.6, 72 * 12)
	g.give_way(1.0, Quality.for_files)
	check(g.level > 1 and g.spell == null, "a step given to a file is no fall")


## On the Steam Frame step 0 read 10.9 to 11.05 ms of an 11.1 ms line, and a cost measured 1 % high held it back 19 s.
func _a_step_held_close_under_the_line_is_given_back() -> void:
	var g := _governed_at(0)
	for i in 3:
		_feed(g, BUDGET * 0.796, 72 * 12)
		g.step(BUDGET * 0.9, BUDGET, DT * 2.0)
		g.step(BUDGET * 0.9, BUDGET, DT)
		var frames := 0
		while g.level > 0 and frames < 72 * 60:
			g.step(BUDGET * (0.53 + 0.005 * i if g.level < 3 else 0.44), BUDGET, DT)
			frames += 1
		check(frames <= 72 * 10, "stall %d is given back after %.1f s" % [i, frames * DT])


func _a_step_just_over_the_line_is_not_tried_for_ever() -> void:
	for load: float in [0.805, 0.82, 0.83]:
		var g := _governed_at(1)
		_feed(g, BUDGET * 0.7, 72 * 12)
		var falls := 0
		for i in 72 * 600:
			var was := g.level
			g.step(BUDGET * (1.1 if i < 3 else load if g.level == 1 else 0.55), BUDGET, DT)
			falls += int(g.level > was)
		check(falls <= 4, "a step at %.3f of the period is left %d times in ten minutes" % [load, falls])


## On the Steam Frame the next file loading put the first second at step 0 at 11.2 ms of an 11.1 ms line, which it held
## at 10.9 after, and the ladder stood at step 1 for five files.
func _an_average_the_timer_may_be_out_by_steps_nothing_down() -> void:
	var g := _governed_at(0)
	check(_feed(g, BUDGET * 0.81, 72 * 3) == 0, "1 %% over the line is the timer's, but it stepped down to %d" % g.level)
	check(_feed(g, BUDGET * 0.785, 72 * 10) == 0 and _feed(g, BUDGET * 0.81, 72 * 3) == 0, "nor does it later, for a moment")
	check(_feed(_governed_at(0), BUDGET * 0.83, 72 * 3) > 0, "4 % over it is not")
	check(_feed(g, BUDGET * 0.81, 72 * 5) > 0, "and neither is 1 % that stays")


## Measured on a Steam Frame: the average at step 1 rose past what fits for under a second as a file was read, and step 0
## was 88 s away.
func _a_moment_without_room_ends_no_quick_way_back() -> void:
	var g := Quality.Governor.new(10, PackedInt32Array([0]), 0, PackedFloat32Array([0.37]))
	_feed(g, BUDGET * 0.785, 72 * 12)
	_feed(g, BUDGET * 0.87, 2)
	check(g.level == 1, "a stall takes it to step 1, not %d" % g.level)
	_feed(g, BUDGET * 0.53, 130)
	_feed(g, BUDGET * 0.63, 54)
	check(g.level == 1 and _feed_until(g, BUDGET * 0.53, 72 * 7, 0) == 0, "and step 0 is back within 10 s of it, not held at %d" % g.level)


## On the Steam Frame, 2.6 s after the climb to step 0: its frames read 13.9 ms, which put the average over the line.
func _a_stall_that_lifts_the_average_over_the_line_is_given_back() -> void:
	var g := _governed_at(0)
	_feed(g, BUDGET * 0.792, 72 * 12)
	for gap: float in [12.0, 2.6]:
		_feed(g, BUDGET * 0.792, int(72 * gap))
		_feed_dt(g, BUDGET, 2, DT * 2.0)
		check(g.level > 0, "a stall takes step 0")
		var frames := 0
		while g.level > 0 and frames < 72 * 60:
			g.step(BUDGET * (0.53 if g.level < 3 else 0.44), BUDGET, DT)
			frames += 1
		check(frames <= 72 * 10, "and is given back after %.1f s" % [frames * DT])


## On the Steam Frame a stall took the step as a file arrived; the file stood 35 s at step 3 with no room to climb.
func _a_step_a_stall_took_is_given_back_once_a_file_drawn_since_is_gone() -> void:
	var g := _governed_at(0)
	_feed(g, BUDGET * 0.792, 72 * 12)
	_feed_dt(g, BUDGET, 2, DT * 2.0)
	_feed(g, BUDGET * 0.44, 72)
	g.let_in_file()
	check(_feed(g, BUDGET * 0.7, 72 * 35) == 3, "held at step 3 while the file stands")
	var frames := 0
	while g.level > 0 and frames < 72 * 60:
		g.step(BUDGET * (0.53 if g.level < 3 else 0.44), BUDGET, DT)
		frames += 1
	check(frames <= 72 * 10, "and climbed back %.1f s after it" % [frames * DT])


## Measured on a Steam Frame: step 3 draws the file in 0.63 of the period and step 1 in 0.71, but was priced at 0.83.
func _a_step_a_file_leaves_room_for_is_climbed_to() -> void:
	var g := _governed_at(0)
	_feed(g, BUDGET * 0.792, 72 * 12)
	_feed_dt(g, BUDGET, 2, DT * 2.0)
	_feed(g, BUDGET * 0.458, 72)
	g.let_in_file()
	check(g.level == 3, "a stall takes it to step 3, not %d" % g.level)
	check(_feed_until(g, BUDGET * 0.631, 72 * 10, 1) == 1, "the step the file leaves room for is climbed to within 10 s, not held at %d" % g.level)
	check(_feed_until(_governed_at(3), BUDGET * 0.631, 72 * 90, 1) == 1, "and so it is from a start there")


func _load_that_leaves_no_room_after_a_step_down_holds_it_until_it_goes() -> void:
	var g := _governed_at(0)
	# One from before the step down is in what it was taken for.
	g.let_in_file()
	_feed(g, BUDGET * 0.792, 72 * 12)
	_feed_dt(g, BUDGET, 2, DT * 2.0)
	_feed(g, BUDGET * 0.44, 72)
	check(_feed(g, BUDGET * 0.7, 72 * 20) == 3, "no pop back up amid it, but step %d" % g.level)
	check(_feed_until(g, BUDGET * 0.44, 72 * 10, 0) == 0, "and the steps are back within 10 s of its end, not %d" % g.level)


func _a_stall_minutes_after_a_burst_of_them_waits_no_longer() -> void:
	var g := Quality.Governor.new(10, PackedInt32Array([0]))
	var stall := func(limit: int) -> void:
		_feed(g, BUDGET * 1.1, 2)
		_feed_until(g, BUDGET * 0.3, limit, 0)
	for i in 4:
		_feed(g, BUDGET * 0.3, 72)
		stall.call(72 * 100)
	_feed(g, BUDGET * 0.3, 72)
	_feed(g, BUDGET * 1.1, 2)
	_feed(g, BUDGET * 0.78, 72 * 300)
	_feed_until(g, BUDGET * 0.3, 72 * 300, 0)
	_feed(g, BUDGET * 0.3, 72)
	stall.call(72 * 10)
	check(g.level == 0, "a stall minutes after the last is back within 10 s, not at step %d" % g.level)


func _calm_from_before_a_file_was_priced_takes_no_step_up() -> void:
	var g := Quality.Governor.new(10, PackedInt32Array(), 5)
	_feed_until(g, BUDGET * 0.3, 72 * 10, 4)
	_feed(g, BUDGET * 0.3, 72 * 3 - 5)
	for i in 100:
		g.pass_by()
	_feed(g, BUDGET * 0.78, 72 * 2)
	check(g.level == 4, "the scene grown while a file was priced, not to step %d" % g.level)


## A fall from step 0 to 3 on the Steam Frame, 11.0 to 6.1 ms: priced whole, the step to 1, which held 7.5 ms, waited 64 s.
func _a_step_down_past_several_levels_prices_each_by_its_share() -> void:
	var g := _governed_at(0)
	_feed(g, BUDGET * 0.796, 72 * 3)
	g.step(BUDGET * 0.907, BUDGET, DT * 2.0)
	g.step(BUDGET * 0.907, BUDGET, DT)
	check(g.level == 3, "one stall takes it past two levels, to %d" % g.level)
	_feed(g, BUDGET * 0.445, 72 + 10)
	var priced := g.cost(3, BUDGET) / (BUDGET * 0.445)
	check(priced > 0.21 and priced < 0.25, "the two costs multiply, so the first is %.3f of the frame, as pinned steps read" % priced)
	_feed_until(g, BUDGET * 0.445, 72 * 10, 0)
	check(g.level <= 1, "and the first is climbed back within 10 s, not held at %d" % g.level)


## A Quest 2 turned to the meadow from the air, by what its steps read: over the line until step 12.
func _a_step_down_goes_as_far_as_the_last_ones_saving_says() -> void:
	var reads := func(level: int) -> float: return BUDGET * (0.945 - 0.025 * (level - 6))
	var g := _governed_at(6)
	var seconds := 0.0
	var met := []
	while reads.call(g.level) > BUDGET * Quality.Governor.LINE and seconds < 10.0:
		var was := g.level
		g.step(reads.call(g.level), BUDGET, DT)
		seconds += DT
		if g.level != was:
			met.append(g.level)
	check(met == [7, 10, 12], "a first frame's step, one by what an unmeasured step saves, one by what it saved: %s" % [met])
	check(seconds < 2.5, "the line is met once one step has shown its saving, after %.1f s" % seconds)
	check(g.level == 12, "no further than it takes, to %d" % g.level)
	var before := g.level
	_feed(g, BUDGET * 0.6, 72 * 4)
	check(g.level == before - 1, "and each level costs its own part to climb, to %d" % g.level)
	g = Quality.Governor.new(10, PackedInt32Array([3]))
	for i in 72 * 3:
		g.step(BUDGET * (0.98 - 0.02 * g.level), BUDGET, DT)
		if g.level > 2:
			break
	check(g.level == 3, "nor past a step seen at once, to %d" % g.level)


func _governed_at(level: int) -> Quality.Governor:
	return Quality.Governor.new(Quality.ladder.size() - 1, Quality.popping(), level, Quality.shares(false), Quality.idle(false))


## Measured: a Quest 2 drawing heavy avatars ran every frame at the fourth refresh, PAUSE periods apart, so a steady
## gap is the scene's cost, not a pause.
func _frames_steadily_four_refreshes_apart_step_down() -> void:
	var period := DT * 1000.0
	var g := Quality.Governor.new(10)
	for i in 72 * 2:
		g.step(period * UNDER_LINE, period, DT)
	for i in 30:
		g.step(period * 1.04, period, DT * Quality.Governor.PAUSE * 1.01)
	check(g.level > 0, "frames four refreshes apart for a second and a half step down, at %d" % g.level)
	for i in 72 * 2:
		g.step(period * UNDER_LINE, period, DT)
	var at := g.level
	g.step(period * 2.0, period, 0.4)
	g.step(period * 2.0, period, DT)
	check(g.level == at, "a stall after them still reads as one, at %d from %d" % [g.level, at])


## A photo's frames take 45 ms; the two after a cover still read its time.
func _frames_the_player_does_not_see_step_nothing_down() -> void:
	for see in [false, true]:
		var g := Quality.Governor.new(10)
		_feed(g, BUDGET * UNDER_LINE, 72 * 2)
		for i in 30:
			g.step(BUDGET * 1.3, BUDGET, 0.045, true, see)
		_feed(g, BUDGET * 1.3, 2)
		_feed(g, BUDGET * UNDER_LINE, 72 * 2)
		check((g.level == 0) != see, "%s, a cover's frames leave the governor at %d" % ["seen" if see else "unseen", g.level])


func _a_step_up_that_shows_at_once_waits_longest_and_longer_each_time_undone() -> void:
	var pops := Quality.popping()
	check(pops == PackedInt32Array([Quality.START - 3, Quality.START - 2, Quality.START - 1, Quality.ladder.size() - 5, Quality.ladder.size() - 4, Quality.ladder.size() - 3, Quality.ladder.size() - 2]), "the steps into 2x MSAA, each smaller swapchain, shadows off, a lower 3D scale, unlit rooms and people without their own files pop, got %s" % [pops])
	var g := Quality.Governor.new(10, PackedInt32Array([0]))
	_feed(g, BUDGET * 0.1, 72 * 2)
	_down(g)
	check(_feed(g, BUDGET * 0.1, 72 * 30) == 1, "a step up that pops waits more than a calm spell")
	check(_feed_until(g, BUDGET * 0.1, 72 * 40, 0) == 0, "and is taken after the longest calm")
	_feed(g, BUDGET * 0.1, 72 * 2)
	_down(g)
	check(g.level == 1, "undone at once")
	var longest := int(72 * Quality.Governor.CALM_SECONDS_MAX)
	check(_feed(g, BUDGET * 0.1, longest + 72 * 30) == 1, "it waits longer than the longest calm")
	check(_feed_until(g, BUDGET * 0.1, longest + 72 * 10, 0) == 0, "and is taken again after twice the longest calm")
	_feed(g, BUDGET * 0.1, 72 * 2)
	_down(g)
	check(_feed(g, BUDGET * 0.1, 3 * longest + 72 * 30) == 1, "undone again, it waits twice as long again")
	check(_feed_until(g, BUDGET * 0.1, longest + 72 * 10, 0) == 0, "and is taken after it")
	_feed(g, BUDGET * 0.1, 72 * 2)
	_down(g)
	check(_feed(g, BUDGET * 0.1, 3 * longest + 72 * 30) == 1, "undone a third time, it waits as long")
	check(_feed_until(g, BUDGET * 0.1, longest + 72 * 10, 0) == 0, "and no longer: a longer calm than that is rare in play")


func _feed_map(m: Quality.Map, on_ms: float, off_ms: float, seconds: float) -> bool:
	for i in int(seconds * 72):
		m.step(on_ms if m.on else off_ms, BUDGET, DT)
	return m.on


func _a_density_map_that_costs_the_frame_comes_off() -> void:
	var m := Quality.Map.new()
	check(not _feed_map(m, 25.0, 12.0, 2.0), "a map that makes the frame twice as dear comes off")
	check(not _feed_map(m, 25.0, 12.0, 30.0), "and stays off while the frame without it runs over the line")


func _a_density_map_that_saves_stays_on() -> void:
	var m := Quality.Map.new()
	check(_feed_map(m, 15.0, 16.0, 30.0), "a map that saves stays on, however long the frame runs over the period")
	m = Quality.Map.new()
	check(_feed_map(m, 15.0, 13.0, 30.0), "as does one that costs less than a fifth of the frame")


## Measured on a Quest 2: a frame over the line and under the period made every refresh with the map on; one trial off
## held every fourth refresh.
func _a_frame_that_makes_every_refresh_keeps_the_map() -> void:
	var line := BUDGET * Quality.Governor.LINE
	var m := Quality.Map.new()
	var switches := 0
	for i in 60 * 72:
		var was := m.on
		m.step(lerpf(line, BUDGET, 0.9) if m.on else BUDGET * 1.1, BUDGET, DT)
		switches += int(m.on != was)
	check(m.on and switches == 0, "a frame over the line and under the period is never tried without the map: %d switches in a minute" % switches)
	check(not _feed_map(m, BUDGET * 1.02, BUDGET * 0.7, 2.0), "just past the period, a map that makes the frame dearer comes off")


func _the_density_map_is_tried_again_once_calm() -> void:
	var m := Quality.Map.new()
	_feed_map(m, 100.0, 25.0, 2.0)
	check(_feed_map(m, 5.0, 5.5, Quality.Map.CALM_SECONDS + 2.0), "a calm frame puts the map back on, where it costs nothing")
	_feed_map(m, 100.0, 25.0, 2.0)
	check(not _feed_map(m, 30.0, 5.0, Quality.Map.CALM_SECONDS + 1.0), "a map still dear when tried again comes off again")
	_feed_map(m, 30.0, 25.0, 0.5)
	check(not _feed_map(m, 30.0, 5.0, Quality.Map.CALM_SECONDS * 2.0 - 0.5), "and the next try waits twice as long")
	check(_feed_map(m, 5.0, 5.0, Quality.Map.CALM_SECONDS * 2.0 + 2.0), "then tries again")


## Measured on a Quest 2: a fresh timber village seen from the air, after a trial off that saved nothing, drew seven
## times dearer with the map, at 6 fps.
func _a_map_suddenly_dear_comes_off_at_once() -> void:
	var m := Quality.Map.new()
	_feed_map(m, 15.0, 16.0, 2.0)
	check(m.on, "a map whose trial saved nothing is back on")
	var dt := 1.0 / 6.0
	var seconds := 0.0
	while m.on and seconds < 5.0:
		m.step(170.0, BUDGET, dt)
		seconds += dt
	check(not m.on and seconds <= 0.5, "frames many times the line take it off within half a second: %.2f s" % seconds)
	for i in 30:
		m.step(170.0 if m.on else 25.0, BUDGET, dt)
	check(not m.on, "and it stays off once that saved most of the frame")
	check(_feed_map(m, 5.0, 5.0, Quality.Map.CALM_SECONDS + 2.0), "and goes back on once the frame is calm")
	m = Quality.Map.new()
	for i in 2:
		m.step(40.0, BUDGET, DT)
	check(_feed_map(m, 8.0, 9.0, 1.0), "dear frames for less than a quarter of a second leave a map that saves on")
	m = Quality.Map.new()
	m.step(170.0, BUDGET, 0.4)
	check(_feed_map(m, 8.0, 9.0, 1.0), "as does one stalled frame, however long")
	m = Quality.Map.new()
	_feed_map(m, 13.0, 16.0, 2.0)
	for i in 2:
		m.step(170.0, BUDGET, dt)
	check(_feed_map(m, 13.0, 16.0, 30.0), "a spike after a trial that saved nothing leaves a map that saves on")
	m = Quality.Map.new()
	_feed_map(m, 100.0, 5.0, 2.0)
	check(not m.on, "a map five times dearer is off")
	var waited := 0.0
	while not m.on and waited < Quality.Map.CALM_SECONDS_MAX:
		m.step(5.0, BUDGET, dt)
		waited += dt
	var held := 0.0
	while m.on and held < 5.0:
		m.step(250.0, BUDGET, dt)
		held += dt
	check(not m.on and held <= 0.5, "tried back on once calm, it comes off within half a second: %.2f s" % held)
	m = Quality.Map.new()
	var on_steps := 0
	for i in int(60.0 / dt):
		m.step(250.0 if m.on else 100.0, BUDGET, dt)
		on_steps += int(m.on)
	check(on_steps * dt < 6.0, "a map that costs most of a frame still dear without it stays off: on %.1f s of 60" % (on_steps * dt))
	m = Quality.Map.new()
	var toggles := 0
	var was := m.on
	for i in int(4.0 * Quality.Map.RETRY_SECONDS / dt):
		m.step(170.0, BUDGET, dt)
		toggles += int(m.on != was)
		was = m.on
	check(toggles <= 8, "a frame as dear without the map tries it off at most once a retry wait: %d switches in four" % toggles)


func _a_file_is_priced_by_what_its_frames_measure() -> void:
	var line := 1000.0 / 72.0 * Quality.Governor.LINE
	var p := Quality.People.new()
	var refused: Array[String] = []
	var reopened := [0]
	p.refused.connect(func(key: String, _tried: bool) -> void: refused.append(key))
	p.reopened.connect(func() -> void: reopened[0] += 1)
	for i in Quality.People.FRAMES - 1:
		p.measure(Vector2(8.0, 0.0))
	check(not p.measured(), "one frame short of the window nothing is priced")
	p.measure(Vector2(8.0, 0.0))
	check(p.measured(), "a full window prices files")
	check(_let_in(p, "dear", line), "an unmeasured file is let in to be measured: %s" % p.why)
	check(not p.admit("cheap", line), "another waits while the headroom is held for it: %s" % p.why)
	for i in Quality.People.FRAMES:
		p.measure(Vector2(6.0, 0.0))
	check(p.trial.key == "dear", "out of view a file is not measured")
	_try(p, 26.0, Quality.Map.TRIAL_FRAMES / 2)
	for i in Quality.People.FRAMES:
		p.measure(Vector2(26.0, 0.0))
	_try(p, 26.0, Quality.Map.TRIAL_FRAMES / 2)
	check(p.trial != null and refused.is_empty(), "a file that leaves view before its trial ends starts over")
	p.measure(Vector2(26.0, 0.0), true)
	check(p.trial == null and refused == ["dear"], "a file most of whose frames pass the line is refused without the rest: %s" % p.why)
	check("18.00 ms" in p.why, "against the frames before it was let in, however the frames since run: %s" % p.why)
	var offers: int = reopened[0]
	for i in Quality.People.FRAMES - 1:
		p.measure(Vector2(8.0, 0.0))
	check(not p.admit("cheap", line) and "held" in p.why, "the window measured with it is no headroom to price by: %s" % p.why)
	p.measure(Vector2(8.0, 0.0))
	check(reopened[0] == offers, "files are offered again only once the window is measured afresh")
	p.measure(Vector2(8.0, 0.0))
	check(reopened[0] == offers + 1, "and then they are")
	check(not p.admit("dear", line), "a refused file stays refused at its measured cost: %s" % p.why)
	p.measure(Vector2(60.0, 0.0))
	check(_let_in(p, "cheap", line), "another is let in to be measured: %s" % p.why)
	_try(p, 10.5, Quality.Map.TRIAL_FRAMES - 1)
	p.measure(Vector2(60.0, 0.0), true)
	check(refused == ["dear"] and p.trial == null, "a file whose frames hold the line stays drawn, one stalled frame aside: %s" % p.why)
	check("2.50 ms" in p.why, "its cost is the median over the median: %s" % p.why)
	for i in Quality.People.FRAMES:
		p.measure(Vector2(10.5, 0.0))
	check(not p.admit("cheap", line), "a second figure of it is priced at its measured cost against what is left: %s" % p.why)
	for i in Quality.People.FRAMES:
		p.measure(Vector2(8.0, 0.0))
	check(p.admit("cheap", line) and p.trial == null, "with room it is let in at its cost, unmeasured again: %s" % p.why)
	check(not p.admit("cheap", line), "a file just let in takes its share of the room: %s" % p.why)
	for i in Quality.People.SHOWN_FRAMES:
		p.measure(Vector2(8.0, 0.0))
	check(p.admit("cheap", line), "once the median holds it the room is the frames' to measure: %s" % p.why)
	for i in Quality.People.FRAMES:
		p.measure(Vector2(10.5, 0.0))
	check(_let_in(p, "next", line), "an unmeasured file is let in beside it: %s" % p.why)
	_try(p, 11.0, Quality.Map.TRIAL_FRAMES)
	check("0.50 ms" in p.why, "its frames are priced over those the file let in before it is in: %s" % p.why)
	for i in Quality.People.FRAMES:
		p.measure(Vector2(12.0, 0.0))
	check(not p.admit("new", line), "an unmeasured file waits for headroom: %s" % p.why)
	var was: int = reopened[0]
	for i in Quality.People.FRAMES:
		p.measure(Vector2(8.0, 0.0))
	check(reopened[0] > was, "figures standing in are offered again as the frames are measured")
	check(_let_in(p, "new", line), "and it is let in to be measured: %s" % p.why)
	for i in Quality.People.PATIENCE:
		p.measure(Vector2(8.0, 0.0))
	check(p.trial != null, "a figure out of view is waited for")
	p.measure(Vector2(8.0, 0.0))
	check(p.trial == null and refused.back() != "new" and p.cost("new") == Vector2(0.1, 0.0), "and stays drawn at its price off the view once patience runs out: %s" % p.why)
	for i in Quality.People.FRAMES + 1:
		p.measure(Vector2(8.0, 0.0))
	check(_let_in(p, "left", line), "one is let in to be measured: %s" % p.why)
	p.abandon("its figure gone")
	for i in Quality.People.FRAMES:
		p.measure(Vector2(8.0, 0.0))
	check(not p.admit("left", line) and "waiting" in p.why, "a file left unmeasured sits out the next offer: %s" % p.why)
	p.measure(Vector2(8.0, 0.0))
	check(p.admit("left", line), "and is measured in view when offered after it, its time off it kept: %s" % p.why)
	p.abandon("its figure gone")
	check(p.trial == null and refused.back() == "left", "a file no figure draws any longer is left unmeasured")
	for i in Quality.People.FRAMES + 1:
		p.measure(Vector2(8.0, 0.0))
	check(not p.admit("left", line), "left again, it sits out twice as many: %s" % p.why)
	for i in Quality.People.FRAMES:
		p.measure(Vector2(8.0, 0.0))
	check(p.admit("left", line), "and then is measured: %s" % p.why)
	var q := Quality.new(Callable(), null, null)
	check(q.files() and q.way("file", Avatar.Worn.new()).key == "file", "with nothing pacing the picture nothing is priced and every file is drawn whole")
	q.free()


func _a_file_is_drawn_the_dearest_way_its_headroom_takes() -> void:
	var q := Quality.new(Callable(), null, null)
	q.budget_ms = 1000.0 / 72.0
	var room := q.budget_ms * Quality.Governor.LINE - 8.0
	for i in Quality.People.FRAMES:
		q.people.measure(Vector2(8.0, 0.0))
	var worn := Avatar.Worn.new()
	worn.fallback = Avatar.Worn.new()
	worn.fallback.part = Avatar.FALLBACK
	check(Avatar.ways(worn, "k").map(func(w: Avatar.Way) -> String: return w.key) == ["k", "k#plain", "k.fallback", "k.fallback#plain"], "a file's ways run from whole to its creator's fallback, plain")
	q.people._files = _priced({"k": Vector2(room + 1.0, 0.0), "k#plain": Vector2(room - 1.0, 0.0)})
	var way := q.way("k", worn)
	check(q.governor._file_since, "the ladder is told that a file was let in")
	check(way != null and way.key == "k#plain" and way.plain and way.worn == worn, "a file whole past the headroom is drawn plain where that is within it: %s" % q.people.why)
	var refused_ways: Array[String] = []
	q.people.refused.connect(func(key: String, _tried: bool) -> void: refused_ways.append(key))
	var settle := func() -> void:
		for i in Quality.People.FRAMES:
			q.people.measure(Vector2(8.0, 0.0))
	settle.call()
	q.people._files = _priced({"k": Vector2(room + 1.0, 0.0), "k#plain": Vector2(room + 0.5, 0.0), "k.fallback": Vector2(room - 1.0, 0.0)})
	way = q.way("k", worn)
	check(way != null and way.worn == worn.fallback and not way.plain, "and as its creator's fallback where only that is: %s" % q.people.why)
	var a := Avatar.new()
	a.source = "k"
	a.way = way
	settle.call()
	q.people._files = _priced({"k": Vector2(2.0 * room, 0.0), "k#plain": Vector2(2.0 * room - 0.5, 0.0), "k.fallback": Vector2(room - 1.0, 0.0)})
	check(q.dearer(a, worn) == null, "a figure is offered only the ways dearer than the one it is drawn: %s" % q.people.why)
	q.people._files["k#plain"] = _priced({"k#plain": Vector2(room - 0.5, 0.0)})["k#plain"]
	way = q.dearer(a, worn)
	check(way != null and way.key == "k#plain", "and is drawn the dearer way once the headroom takes it: %s" % q.people.why)
	a.free()
	settle.call()
	q.people._files = _priced({"w": Vector2(room + 0.5, 0.0)})
	check(not q.people.admit("w", q.budget_ms * Quality.Governor.LINE) and q.people.admit("w", q.budget_ms * Quality.Governor.LINE, Vector2(1.0, 0.0)), "a way within the headroom only with the price of what it replaces freed is let in in its place")
	check(is_equal_approx(q.people._headroom(q.budget_ms * Quality.Governor.LINE).x, 0.5), "and takes only what it costs over that: %.3f" % q.people._headroom(q.budget_ms * Quality.Governor.LINE).x)
	settle.call()
	q.people._files = _priced({})
	check(not q.people.admit("n", q.budget_ms * Quality.Governor.LINE, Vector2(1.0, 1.0)) and is_equal_approx(q.people.trial.room.x, room + 1.0), "unpriced, it is measured off the view against the headroom with that freed: %s" % q.people.why)
	q.people.trial.rung = 2
	q.people._files.n.reads_off(Vector2(room + 0.5, 0.0), q.budget_ms * Quality.Governor.LINE * Quality.People.MAIN - Quality.People.SLACK + 0.5, 1.0, 0, true)
	check(not q.people.admit("n", q.budget_ms * Quality.Governor.LINE) and q.people.trial != null and not q.people.trial.shown and refused_ways.is_empty(), "a figure freeing less than the one it was priced for, past its headroom, leaves it to that one unrefused: %s" % q.people.why)
	check(q.people.admit("n", q.budget_ms * Quality.Governor.LINE, Vector2(1.0, 1.0)) and is_equal_approx(q.people.trial.before.x, 8.0 - 1.0) and is_equal_approx(q.people.trial.limit.x, 8.0 + room), "then measured in view over the frames less what it replaces, held to the frame the headroom allows: %s" % q.people.why)
	q.people.abandon("done")
	settle.call()
	q.people._files = _priced({})
	check(q.way("u", worn) == null and q.people.trial.key == "u", "an unpriced file is measured whole first, its figure standing in: %s" % q.people.why)
	check(q.way("v", worn) == null, "no other way is let in while it is: %s" % q.people.why)
	q.free()


func _a_file_is_priced_at_the_width_it_stands_at() -> void:
	var line := 1000.0 / 72.0 * Quality.Governor.LINE
	for fixed: float in [0.1, 1.2]:
		for by_pixels: float in [0.6, 4.0, 12.0]:
			for width: float in [0.05, 0.2, 0.4, 1.0, 3.0]:
				var p := Quality.People.new()
				for i in Quality.People.FRAMES:
					p.measure(Vector2(line - 3.5, 0.0))
				p.admit("f", line, Vector2.ZERO, false, width)
				while p.trial != null and p.trial.off_view():
					_off(p, fixed + by_pixels * pow(p.trial.rungs[p.trial.rung], 2.0), Quality.Map.TRIAL_FRAMES)
				var there := fixed + by_pixels * pow(minf(width, 1.0), 2.0)
				check(is_equal_approx(p._files.f.ms.x, there) and (p.trial != null) == (there < 3.5 * Quality.People.DEAR), "a file of %.1f ms and %.1f by its pixels takes %.2f at %.2f of the eyes' width, and is tried short of three times the headroom: %s" % [fixed, by_pixels, there, width, p.why])
	check(Quality.People.reckoned(Vector2(3.0, 0.0), Vector2(2.0, 0.0), [0.125, 0.5], 0.1).x >= 0.0 and Quality.People.reckoned(Vector2.ZERO, Vector2(4.0, 0.0), [0.125, 0.25], 0.05).x >= 0.0, "noise reckons no file at less than nothing")
	check(Quality.People.Trial.new("f", Vector2.ONE, Vector2.ZERO, 0.2).rungs[1] == 0.25 and Quality.People.Trial.new("f", Vector2.ONE, Vector2.ZERO, 0.3).rungs[1] == 0.5, "a small figure is drawn no wider than it needs off the view")


func _a_file_is_judged_by_its_frames_in_the_scene() -> void:
	var line := 1000.0 / 72.0 * Quality.Governor.LINE
	var p := Quality.People.new()
	var refused: Array[String] = []
	p.refused.connect(func(key: String, _tried: bool) -> void: refused.append(key))
	var settle := func() -> void:
		for i in Quality.People.FRAMES + 1:
			p.measure(Vector2(line - 1.0, 0.0))
	settle.call()
	check(_let_in(p, "cheaper", line, 2.5) and refused.is_empty(), "a file past the headroom off the view is still tried in the scene: %s" % p.why)
	_try(p, line - 0.5, Quality.Map.TRIAL_FRAMES)
	check(is_equal_approx(p.cost("cheaper").x, 0.5), "and stays where it takes less there: %s" % p.why)
	settle.call()
	_let_in(p, "dear", line)
	_try(p, line + 2.0, Quality.Map.TRIAL_FRAMES)
	check(refused == ["dear"] and is_equal_approx(p._files.dear.taken.x, 3.0) and p.cost("dear") == Vector2.ZERO and p.held_out("dear", false)[0][5] == "in the scene", "one past the line there is refused at what it took: %s" % p.why)
	var offers := func(width: float, at := 0) -> int:
		p.step = at
		for n in 40:
			settle.call()
			if p.admit("dear", line, Vector2.ZERO, false, width):
				return n + 1
		return -1
	check(offers.call(1.0) >= Quality.People.RETRY and p.trial.shown, "one reading may be of a spike, so it is tried once more: %s" % p.why)
	_try(p, line + 2.0, Quality.Map.TRIAL_FRAMES)
	check(offers.call(1.0) == -1, "where two agree, as wide it is not drawn over the line again: %s" % p.why)
	check(offers.call(0.5) == 1 and p.trial.shown, "further off, where it may fit, it is: %s" % p.why)
	_try(p, line + 2.0, Quality.Map.TRIAL_FRAMES)
	check(offers.call(0.5, 3) > Quality.People.RETRY, "and at a lower step, once it sat out its offers: %s" % p.why)
	_try(p, line - 0.25, Quality.Map.TRIAL_FRAMES)
	settle.call()
	check(p.admit("dear", line, Vector2.ZERO, false, 0.5) and p.trial == null, "another as far off is let in by its price: %s" % p.why)
	settle.call()
	check(p.admit("dear", line, Vector2.ZERO, false, 1.0) and p.trial != null, "one nearer is measured: %s" % p.why)
	p.abandon("")
	for i in Quality.People.FRAMES:
		p.measure(Vector2(line - 1.0, 0.0))
	p.step = 0
	check(not p.admit("dear", line, Vector2.ZERO, false, 0.5) and "waiting" in p.why, "one left unmeasured sits out an offer though its last reading fits: %s" % p.why)
	settle.call()
	check(p.admit("dear", line, Vector2.ZERO, false, 0.5) and p.trial != null, "and at a dearer step is measured again: %s" % p.why)


func _a_second_figure_past_the_line_leaves_the_first_its_price() -> void:
	var line := 1000.0 / 72.0 * Quality.Governor.LINE
	var p := Quality.People.new()
	var refused := []
	p.refused.connect(func(key: String, tried: bool) -> void: refused.append([key, tried]))
	var settle := func(ms: float) -> void:
		for i in Quality.People.FRAMES + 1:
			p.measure(Vector2(ms, 0.0))
	settle.call(line - 2.0)
	_let_in(p, "f", line)
	p.trial.width = 0.5
	_try(p, line - 1.5, Quality.Map.TRIAL_FRAMES)
	check(is_equal_approx(p.cost("f").x, 0.5) and p._files.f.width == 0.5, "a file is priced at the width its figure stood at as it was measured: %s" % p.why)
	settle.call(line - 1.5)
	check(p.admit("f", line, Vector2.ZERO, false, 1.0) and p.trial.shown, "a nearer figure of it is measured: %s" % p.why)
	_try(p, line + 1.0, Quality.Map.TRIAL_FRAMES)
	check(refused == [["f", true]], "past the line only that figure is refused: %s" % [refused])
	check(is_equal_approx(p.cost("f").x, 0.5) and p._files.f.width == 0.5, "and the one drawn keeps its price: %s" % p.cost("f"))
	var offers := 0
	for n in 40:
		settle.call(line - 1.5)
		offers += 1
		if p.admit("f", line, Vector2.ZERO, false, 1.0):
			break
	check(offers >= Quality.People.RETRY and p.trial != null, "the nearer one sits out its offers before it is drawn again: %d" % offers)
	p.abandon("")
	settle.call(line - 1.5)
	check(p.admit("f", line, Vector2.ZERO, false, 0.5) and p.trial == null, "one as far off as the first is let in by its price meanwhile: %s" % p.why)
	settle.call(line - 2.0)
	_let_in(p, "behind", line)
	for i in Quality.People.PATIENCE + 1:
		p.measure(Vector2(line - 2.0, 0.0))
	check(p._files.behind.read == Quality.People.Read.OFF_VIEW and p._files.behind.fitted, "a file whose figure never stood in view keeps the price it has off it, named so: %s" % p.why)


func _a_figure_not_yet_drawn_leaves_the_one_that_is() -> void:
	var line := 1000.0 / 72.0 * Quality.Governor.LINE
	var p := Quality.People.new()
	var refused := []
	p.refused.connect(func(key: String, tried: bool) -> void: refused.append([key, tried]))
	var settle := func(ms: float) -> void:
		for i in Quality.People.FRAMES + 1:
			p.measure(Vector2(ms, 0.0))
	settle.call(line - 2.0)
	_let_in(p, "f", line)
	p.trial.width = 0.3
	_try(p, line - 1.0, Quality.Map.TRIAL_FRAMES)
	settle.call(line - 1.0)
	p.gives = 20.0
	check(not p.admit("f", line, Vector2.ZERO, false, 0.6) and p.wants > 0.0 and not p.trial.shown, "a nearer figure waits for its step: %s" % p.why)
	for i in Quality.People.PATIENCE + 1:
		p.measure(Vector2(line - 1.0, 0.0))
	check(refused == [["f", true]] and p.cost("f").x > 0.0, "left unmeasured, it takes only itself: %s, %s" % [refused, p.why])


func _a_turn_of_the_view_is_no_part_of_a_files_price() -> void:
	var line := 10.0
	var p := Quality.People.new()
	var settle := func(ms: float) -> void:
		for i in Quality.People.FRAMES + 1:
			p.measure(Vector2(ms, 0.0))
	settle.call(5.0)
	_let_in(p, "f", line)
	_try(p, 11.5, Quality.Map.TRIAL_FRAMES)
	check(is_equal_approx(p._files.f.taken.x, 6.5), "a file tried as the view turned to dearer scenery reads as all of it: %s" % p.why)
	settle.call(11.0)
	check(p.held_out("f", false)[0][1] == 0.5, "until the frames after it say what of that was not the file's: %s" % p._files.f.taken)
	settle.call(5.0)
	check(p.admit("f", line) and p.trial.shown, "and is tried again where the headroom holds it: %s" % p.why)
	_try(p, 4.0, Quality.Map.TRIAL_FRAMES)
	check(p.cost("f").x > 0.0, "one tried as the view turned to cheaper is priced over nothing: %s" % p.cost("f"))
	var q := Quality.People.new()
	for i in Quality.People.FRAMES + 1:
		q.measure(Vector2(line - 0.2, 4.0))
	q.admit("cold", line)
	for i in Quality.People.DEAR_FRAMES:
		q.probe(Vector2(0.7, 7.0), true)
	check(q.trial == null and q.held_out("cold", false)[0][2] == 0.0, "a first evaluation refused by the GPU's time says nothing of the main thread's: %s" % q.why)
	for i in Quality.People.FRAMES * 2:
		q.measure(Vector2(2.0, 4.0))
	q.admit("cold", line)
	check(q.trial != null, "so it is tried once the GPU has room: %s" % q.why)
	for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
		q.probe(Vector2(0.1, 3.0 if i % 8 == 7 else 6.0), true)
	check(q.trial != null and q._files.cold.least(1.0, 0, false).y == 3.0, "nor does the main thread running slow as it was read: %s" % q.why)


func _one_bad_reading_holds_no_file_out_for_good() -> void:
	var line := 10.0
	var most := line * Quality.People.MAIN - Quality.People.SLACK
	var settle := func(p: Quality.People, ms: Vector2) -> void:
		for i in Quality.People.FRAMES + 1:
			p.measure(ms)
	# Whether "f" is let in within `n` offers, its frames there taking 0.5 ms.
	var fits_by := func(p: Quality.People, n: int, frame: Vector2) -> bool:
		for i in n:
			settle.call(p, frame)
			if p.admit("f", line) and p.trial == null:
				return true
			while p.trial != null and p.trial.off_view():
				p.probe(Vector2(0.1, 0.5), true)
			if p.trial != null and p.trial.shown:
				for k in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
					p.measure(frame + Vector2(0.5, 0.5), true)
		return false
	var p := Quality.People.new()
	settle.call(p, Vector2(8.0, 0.0))
	_let_in(p, "f", line)
	_try(p, 11.0, Quality.Map.TRIAL_FRAMES)
	check(fits_by.call(p, Quality.People.RETRY + 6, Vector2(8.0, 0.0)), "a spike of the GPU's as it was tried in the scene: %s" % p.why)
	p = Quality.People.new()
	settle.call(p, Vector2(2.0, most - 2.0))
	p.admit("f", line)
	for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
		p.probe(Vector2(0.1, 2.5), true)
	check(p.trial == null and p.held_out("f", false)[0][2] == 2.5, "read off the view as the main thread ran slow it is refused: %s" % p.why)
	check(fits_by.call(p, Quality.People.RETRY + 6, Vector2(2.0, most - 2.0)), "and read again: %s" % p.why)
	p = Quality.People.new()
	settle.call(p, Vector2(2.0, most - 2.0))
	for n in 2:
		p.admit("f", line)
		for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
			p.probe(Vector2(0.1, 2.5), true)
		for i in Quality.People.RETRY + 2:
			settle.call(p, Vector2(2.0, most - 2.0))
	check(p._files.f.agreed and not p.admit("f", line) and p.trial == null, "where two readings agree it is held out unread: %s" % p.why)
	# Read once as the main thread ran slow, then refused twice in the scene by the GPU alone.
	p = Quality.People.new()
	settle.call(p, Vector2(8.0, most - 3.0))
	for n in 2:
		p.admit("f", line)
		for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
			if p.trial != null and p.trial.off_view():
				p.probe(Vector2(0.1, 2.5), true)
		settle.call(p, Vector2(8.0, most - 3.0))
		p.admit("f", line)
		for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
			if p.trial != null:
				p.measure(Vector2(11.0, most - 2.5), true)
		for i in Quality.People.RETRY + 2:
			settle.call(p, Vector2(8.0, most - 3.0))
	check(p._files.f.agreed and p._files.f.where == Quality.People.Read.SCENE, "two tries in the scene agree on the GPU's time: %s" % p.why)
	check(p.held_out("f", false)[0][2] == 2.5, "the record names the main thread's time that holds it: %s" % [p.held_out("f", false)])
	check(fits_by.call(p, Quality.People.RETRY_MAX, Vector2(5.0, most - 2.0)), "a slow reading of the main thread's off the view holds it to nothing the scene did not show: %s" % p.why)
	# The step the first reading refused it at is not the second's, a spike.
	p = Quality.People.new()
	var f := Quality.People.File.new()
	for ms: Array in [[9.0, 0], [8.0, 5]]:
		f.reads_off(Vector2(ms[0], 0.5), 0.5, 1.0, ms[1], true)
		f.refuse(Vector2(ms[0], 0.5), 1.0, ms[1], Quality.People.Read.OFF_VIEW)
	p._files = {"f": f}
	p.step = 5
	check(not f.agreed and fits_by.call(p, Quality.People.RETRY_MAX, Vector2(8.0, 0.0)), "two readings of the GPU's at two steps do not agree: %s" % p.why)
	# Nor does one of the main thread's agree with one of the GPU's.
	p = Quality.People.new()
	p.measure(Vector2(2.0, 1.0))
	p._files = {"f": Quality.People.File.new()}
	for ms: Vector2 in [Vector2(9.0, 0.5), Vector2(0.1, 2.5)]:
		p.trial = Quality.People.Trial.new("f", Vector2(2.0, 2.0), Vector2.ZERO, 0.4, false)
		p.trial.low_cpu = ms.y
		p._past_off_view(ms, 0.4, true)
	check(not p._files.f.agreed and fits_by.call(p, Quality.People.RETRY_MAX, Vector2(3.0, most - 2.0)), "a reading past each line does not hold it at both: %s" % p.why)
	# Of two at one step the lower holds.
	p = Quality.People.new()
	p.measure(Vector2(2.0, 1.0))
	p.trial = Quality.People.Trial.new("f", Vector2(1.0, 5.0), Vector2.ZERO, 0.4, false)
	p._files = {"f": Quality.People.File.new()}
	p._past_off_view(Vector2(3.5, 0.5), 0.4, true)
	p.trial = Quality.People.Trial.new("f", Vector2(1.0, 5.0), Vector2.ZERO, 0.4, false)
	p._past_off_view(Vector2(8.0, 0.5), 0.4, true)
	check(p._files.f.agreed and is_equal_approx(p._files.f.off.x, 3.5), "a spike after a true reading off the view does not take its place: %s" % p._files.f.off)


func _a_file_is_held_to_each_line_by_its_median() -> void:
	var line := 10.0
	var most := line * Quality.People.MAIN - Quality.People.SLACK
	for over: int in [5, 7]:
		var p := Quality.People.new()
		for i in Quality.People.FRAMES + 1:
			p.measure(Vector2(line - 1.0, most - 1.0))
		_let_in(p, "f", line)
		for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
			var at := i - Quality.Map.SETTLE_FRAMES
			p.measure(Vector2(line + 1.0 if at < over else line - 0.5, most + 1.0 if at >= 7 else most - 0.5), true)
		check(p.trial == null and (p.cost("f") != Vector2.ZERO) == (over == 5), "%d of twelve frames past the GPU's line and five past the main thread's: %s" % [over, p.why])


func _a_file_refused_in_the_scene_asks_for_a_step_by_what_it_took_there() -> void:
	var line := 10.0
	var p := Quality.People.new()
	var settle := func() -> void:
		for i in Quality.People.FRAMES + 1:
			p.measure(Vector2(line - 1.0, 0.0))
	settle.call()
	p.gives = 3.0
	_let_in(p, "f", line, 0.5)
	check(p.trial.shown and not p._files.f.asked, "reckoned within the headroom, it asks for no step once read: %s" % p.why)
	p.wants = 0.0
	_try(p, line + 1.0, Quality.Map.TRIAL_FRAMES)
	for n in Quality.People.RETRY + 4:
		settle.call()
		p.admit("f", line)
		if p.wants > 0.0:
			break
	check(is_equal_approx(p.wants, 1.0), "taking more there, it asks for the step that makes that room: %.2f, %s" % [p.wants, p.why])


func _what_was_read_at_a_dearer_step_holds_no_file_out_at_a_lower() -> void:
	var line := 10.0
	var p := Quality.People.new()
	var f := Quality.People.File.new()
	f.reads_off(Vector2(9.0, 0.0), 0.0, 1.0, 0, true)
	for n in 2:
		f.refuse(Vector2(9.0, 0.0), 1.0, 0, Quality.People.Read.OFF_VIEW)
	p._files = {"f": f}
	for i in Quality.People.FRAMES + 1:
		p.measure(Vector2(line - 2.0, 0.0))
	check(not p.admit("f", line) and p.trial == null, "at the step two readings agreed at it is held out: %s" % p.why)
	p.step = 5
	check(not p.admit("f", line) and p.trial != null and p.trial.off_view(), "and read again at a lower: %s" % p.why)
	p.trial = null
	f.off = Vector2(0.1, 9.0)
	check(not p.admit("f", line) and p.trial == null, "but not where the main thread's time refused it, which no step frees: %s" % p.why)
	f = Quality.People.File.new()
	f.reads_off(Vector2(6.0, 0.5), 0.5, 1.0, 0, true)
	f.refuse(Vector2(0.5, 2.0), 1.0, 0, Quality.People.Read.SCENE)
	check(f.least(1.0, 0, false) == Vector2(0.5, 0.5), "what it took in the scene is under the least reckoned off the view: %s" % f.least(1.0, 0, false))
	f.reads(Vector2(0.5, 2.5), 1.0, 0, Quality.People.Read.SCENE)
	f.off = Vector2(0.5, 2.5)
	f.let_in()
	p = Quality.People.new()
	p._files = {"f": f}
	for i in Quality.People.FRAMES + 1:
		p.measure(Vector2(2.0, line * Quality.People.MAIN - Quality.People.SLACK - 2.0))
	check(not p.admit("f", line) and p.trial != null and p.trial.off_view(), "one priced once is read again where that price's main thread holds another out: %s" % p.why)


func _what_a_file_once_took_off_the_view_brings_no_steady_reading() -> void:
	var line := 10.0
	var most := line * Quality.People.MAIN - Quality.People.SLACK
	# Two readings of 2.5 that agree, one frame of them 1.5, and 2 ms free.
	var held := Quality.People.new()
	for n in 2:
		held._files = {"f": held._files.get("f", Quality.People.File.new())}
		held._files.f.reads_off(Vector2(0.1, 2.5), 1.5, 0.125, 0, false)
		held._files.f.refuse(Vector2(0.1, 2.5), 0.125, 0, Quality.People.Read.PART, true)
	var tried := false
	for n in 2 * Quality.People.RETRY_MAX:
		_settle(held, Vector2(2.0, most - 2.0))
		held.admit("f", line)
		tried = tried or held.trial != null
	check(not tried, "two readings that agree off the view hold it out, whatever its least frame took: %s" % held.why)
	# One reading of them, and less than half of it free.
	for room: Array in [[1.1, false], [1.4, true]]:
		held = Quality.People.new()
		held._files = {"f": Quality.People.File.new()}
		held._files.f.reads_off(Vector2(0.1, 2.5), 1.5, 0.125, 0, false)
		held._files.f.refuse(Vector2(0.1, 2.5), 0.125, 0, Quality.People.Read.PART, true)
		_settle(held, Vector2(2.0, most - room[0]))
		held.admit("f", line)
		check((held.trial != null) == room[1], "with %.1f ms free of the 2.5 it took it is read again only where that is half: %s" % [room[0], held.why])
	for fitted: bool in [false, true]:
		var p := Quality.People.new()
		var f := Quality.People.File.new()
		f.reads_off(Vector2(0.1, 2.5), 2.5, 1.0, 0, false)
		if fitted:
			f.reads(Vector2(0.1, 2.5), 1.0, 0, Quality.People.Read.SCENE)
			f.let_in()
		else:
			f.refuse(Vector2(0.1, 2.5), 0.125, 0, Quality.People.Read.PART)
		p._files = {"f": f}
		var room := 2.0 if fitted else 3.0
		var reads := 0
		for n in 400:
			for i in Quality.People.FRAMES + 1:
				p.measure(Vector2(2.0, most - room))
			p.admit("f", line)
			if p.trial != null:
				reads += 1
				for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
					if p.trial != null:
						p.probe(Vector2(0.1, 3.2), true)
		check(reads <= (2 if fitted else 7), "a file that once took less is read off the view less and less%s: %d times in 400 offers" % [", one let in before too" if fitted else "", reads])


func _two_refusals_by_the_main_thread_agree_wherever_they_were_read() -> void:
	var line := 10.0
	var most := line * Quality.People.MAIN - Quality.People.SLACK
	# Refused off the view at one step, then in the scene at another by the main thread or the GPU.
	for second: Array in [[Vector2(9.0, most + 0.5), true], [Vector2(line + 2.0, most - 1.5), false]]:
		var p := Quality.People.new()
		var f := Quality.People.File.new()
		f.reads_off(Vector2(0.1, 2.5), 0.5, 0.125, 0, true)
		f.refuse(Vector2(0.1, 2.5), 0.125, 0, Quality.People.Read.OFF_VIEW, true)
		p._files = {"f": f}
		p.step = 3
		_settle(p, Vector2(8.0, most - 1.5))
		p.admit("f", line)
		for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
			if p.trial != null:
				p.measure(second[0], true)
		check(p.trial == null and f.agreed == second[1], "refused in the scene at %s: %s" % [second[0], p.why])
		if not second[1]:
			continue
		for room: Array in [[2.0 + Quality.People.SLACK - 0.05, false], [2.0 + Quality.People.SLACK + 0.05, true]]:
			f.sits = 0
			_settle(p, Vector2(8.0, most - room[0]))
			p.admit("f", line)
			check((p.trial != null) == room[1], "the lower of the two, 2.0 ms, holds it out of %.2f: %s" % [room[0], p.why])


func _the_main_thread_is_past_its_line_only_while_it_stays() -> void:
	var line := 10.0
	var most := line * Quality.People.MAIN
	var p := Quality.People.new()
	# How far past it `of` is after `frames` more at `work`, asked each frame as the game does.
	var after := func(of: Quality.People, work: float, frames: int) -> float:
		var over := 0.0
		for i in frames:
			of.measure(Vector2(2.0, work))
			over = maxf(over, of.over_main(line))
		return over
	check(after.call(p, most + 1.0, Quality.People.PAST - 1) == 0.0, "not before the window is full")
	check(after.call(p, 0.0, 1) > 0.0, "one good frame is no end of it")
	p = Quality.People.new()
	after.call(p, most + 1.0, Quality.People.PAST - Quality.People.FRAMES)
	check(after.call(p, most - 1.0, Quality.People.PAST) == 0.0, "what took it is gone by its last frames")
	check(is_equal_approx(after.call(p, most + 1.0, Quality.People.PAST), 1.0), "and it is past it again once that stays")
	p = Quality.People.new()
	after.call(p, most + 1.0, Quality.People.PAST - 1)
	p.trial = Quality.People.Trial.new("f", Vector2.ONE)
	check(p.over_main(line) == 0.0 and after.call(p, most + 1.0, Quality.People.FRAMES) == 0.0, "a file being measured is no load that stays")
	p.trial = null
	check(after.call(p, most + 1.0, 1) > 0.0, "its frames left out")
	p = Quality.People.new()
	after.call(p, most + 1.0, Quality.People.PAST - Quality.People.FRAMES)
	p.trial = Quality.People.Trial.new("f", Vector2.ONE)
	after.call(p, most + 1.0, Quality.People.FRAMES)
	p.trial = null
	check(after.call(p, most + 1.0, 1) == 0.0, "nor do its frames fill the window")
	# A full window as a file starts being measured, then as the headroom is read afresh.
	p = Quality.People.new()
	for i in Quality.People.PAST:
		p.measure(Vector2(2.0, most + 1.0))
	p.trial = Quality.People.Trial.new("f", Vector2.ONE)
	check(p.over_main(line) == 0.0, "a full window waits for the trial")
	p.trial = null
	p._stale = 1
	check(p.over_main(line) == 0.0, "and for the headroom read after it")
	p._stale = 0
	p._files = {"f": Quality.People.File.new()}
	p._files.f.reads(Vector2(1.0, 3.0), 1.0, 0, Quality.People.Read.SCENE)
	p._files.f.let_in()
	p.take_back("f", 0.5)
	check(p.held_out("f", false) == [["", 1.0, 3.0, 1.0, 2.5, "in the scene"]], "one taken back is held out by its price: %s" % [p.held_out("f", false)])
	p.admit("g", line)
	check(p.trial == null and p._stale == Quality.People.FRAMES, "and nothing is offered till the headroom is read without it: %s" % p.why)


func _the_gpus_refusals_agree_only_of_one_figure() -> void:
	for first: Array in [[1.0, false, true], [1.0, true, false], [0.5, false, false], [2.0, false, false]]:
		var f := Quality.People.File.new()
		f.refuse(Vector2(3.0, 1.0), first[0], 0, Quality.People.Read.SCENE, first[1])
		f.refuse(Vector2(3.0, 1.0), 1.0, 0, Quality.People.Read.SCENE)
		check(f.agreed == first[2], "at %.1f of the width, by the main thread %s, then at 1.0 by the GPU" % [first[0], first[1]])


func _only_the_main_threads_own_refusals_agree_as_its() -> void:
	var off_view := Quality.People.Read.OFF_VIEW
	var scene := Quality.People.Read.SCENE
	var f := Quality.People.File.new()
	f.refuse(Vector2(0.1, 3.0), 1.0, 0, scene, true)
	f.reads(Vector2(0.1, 1.0), 1.0, 0, scene)
	f.let_in()
	f.refuse(Vector2(0.1, 3.5), 1.0, 0, scene, true)
	check(not f.agreed, "one from before it was let in agrees with none after")
	f = Quality.People.File.new()
	for took: float in [2.5, 4.0]:
		f.reads_off(Vector2(0.1, took), took, 1.0, 0, true)
		f.refuse(Vector2(0.1, took), 1.0, 0, off_view, true)
		f.hold(Vector2(2.0, 2.0))
	check(f.agreed and f.bound.y == 2.5, "two off the view hold it by the lower: %s" % f.bound)
	for n in 2:
		f.refuse(Vector2(0.1, 5.0), 1.0, 0, scene, true)
	check(f.bound.y == 5.0, "and the last two hold it, whatever an earlier one took: %s" % f.bound)
	f = Quality.People.File.new()
	for n in 2:
		f.refuse(Vector2(3.0, 3.0), 1.0, 0, scene)
	check(f.agreed and f.least(1.0, 0, false).y == 3.0, "two by the GPU hold the main thread to what it took: %s" % f.least(1.0, 0, false))
	var line := 10.0
	var p := Quality.People.new()
	_settle(p, Vector2(7.0, line * Quality.People.MAIN + 0.5))
	p.admit("f", line)
	check(p.trial != null, "a file unread is read with the main thread past its line: %s" % p.why)
	for n in Quality.People.DEAR_FRAMES:
		p.probe(Vector2(20.0, 2.5), true)
	check(p.trial == null and not p._files.f.main_refused, "the GPU's dear frames are no refusal of the main thread's: %s" % p.why)


func _the_wearers_own_body_gives_way_to_a_player_it_keeps_out() -> void:
	var line := 10.0
	var most := line * Quality.People.MAIN - Quality.People.SLACK
	var p := Quality.People.new()
	var settle := func(cpu: float) -> void:
		for i in Quality.People.FRAMES + 1:
			p.measure(Vector2(2.0, cpu))
	p._files = {"me#own": _priced({"me#own": Vector2(0.5, 3.0)})["me#own"]}
	settle.call(most + 0.5)
	check(p.stays("me#own", line), "with no one held out it stays past the line: %s" % p.why)
	check(not p.admit("f", line) and p.trial != null and p.trial.off_view(), "a player's file finds no room beside it, and is read off the view: %s" % p.why)
	for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
		if p.trial != null:
			p.probe(Vector2(0.1, 1.0), true)
	check(p.trial == null and p.held_out("f", false)[0][2] == 1.0 and p.held_out("f", false)[0][5] == "off the view", "it is held out by that price: %s" % [p.held_out("f", false)])
	settle.call(most + 0.5)
	check(not p.stays("me#own", line), "so it gives way: %s" % p.why)
	check(not p.stays("me#own", line), "and still does while its next way is built: %s" % p.why)
	p.redrawn("me#own")
	check(p.stays("me#own", line), "but once drawn otherwise, not again at once: %s" % p.why)
	var h: Array = p.held_out("me", true)[0] if not p.held_out("me", true).is_empty() else []
	check(h.size() == 6 and h[2] > h[4], "held out by what is left past what they need: %s" % [h])
	settle.call(most - 2.5)
	check(_let_in(p, "f", line), "they are measured in the room it left: %s" % p.why)
	p._files.f.reads_off(Vector2(0.1, 1.0), 1.0, 1.0, 0, true)
	for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
		p.measure(Vector2(2.5, most - 1.5), true)
	check(p.cost("f").is_equal_approx(Vector2(0.5, 1.0)), "and stay: %s" % p.why)
	settle.call(most - 3.5)
	p._files.f.hold(Vector2.ZERO)
	p._files.f.offered = p._round
	check(not p.admit("me#own", line, Vector2.ZERO, true) and not p.admit_priced("me#own", line, Vector2.ZERO), "where another of it waits for part of the room, it is not worn again: %s" % p.why)
	p._files.f.held = false
	check(p.admit("me#own", line, Vector2.ZERO, true), "and is once none does: %s" % p.why)
	settle.call(most + 0.5)
	p._files["me#own"].sits = 0
	p._files.f.hold(Vector2.ZERO)
	p._files.f.offered = p._round - 2
	check(p.stays("me#own", line), "one no longer there to be offered takes it from no one: %s" % p.why)
	p._files.f.offered = p._round
	p._files.f.where = Quality.People.Read.SCENE
	p._files.f.taken = Vector2(0.5, 4.0)
	check(p.stays("me#own", line), "nor does one its room is not enough for: %s" % p.why)


func _a_file_is_read_while_the_main_thread_makes_the_refresh() -> void:
	var line := 10.0
	var period := line / Quality.Governor.LINE
	for frame: Array in [[Vector2(2.0, period - 0.1), true], [Vector2(2.0, period + 0.1), false], [Vector2(line + 0.1, 1.0), false]]:
		var p := Quality.People.new()
		for i in Quality.People.FRAMES + 1:
			p.measure(frame[0])
		check(not p.admit("f", line) and (p.trial != null) == frame[1], "a frame of %s reads a file off the view: %s" % [frame[0], frame[1]])


func _a_file_dear_off_the_view_is_not_drawn_again_as_the_headroom_swings() -> void:
	var line := 10.0
	var most := line * Quality.People.MAIN - Quality.People.SLACK
	# "f" refused off the view with 2 ms of the GPU's line left, its frame `drawn` ms.
	var refused := func(own: bool, drawn: Vector2) -> Quality.People:
		var p := Quality.People.new()
		_settle(p, Vector2(8.0, most - 2.0))
		p.admit("f", line, Vector2.ZERO, own, 0.4)
		for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
			if p.trial != null and p.trial.off_view():
				p.probe(drawn, true)
		check(p.trial == null and p._files.f.sits > 0, "%s off the view is refused: %s" % [drawn, p.why])
		return p
	# Whether it is read again at once with `frame` and at `width`.
	var again := func(p: Quality.People, frame: Vector2, width: float, own := false) -> bool:
		_settle(p, frame)
		p.admit("f", line, Vector2.ZERO, own, width)
		return p.trial != null
	var dear := Vector2(7.0, 0.5)
	var p: Quality.People = refused.call(false, dear)
	check(not again.call(p, Vector2(7.6, most - 2.0), 0.4), "0.4 ms more brings no early reading: %s" % p.why)
	check(is_equal_approx(p.held_out("f", false)[0][3], 2.0), "it is held to the headroom it was read in: %s" % [p.held_out("f", false)])
	check(not again.call(p, Vector2(7.6, 1.0), 0.4), "nor does the main thread's room, which did not refuse it: %s" % p.why)
	check(again.call(p, Vector2(7.4, most - 2.0), 0.4), "a quarter more does: %s" % p.why)
	p = refused.call(false, dear)
	check(again.call(p, Vector2(8.0, most - 2.0), 0.1), "or its figure further off: %s" % p.why)
	p = refused.call(false, dear)
	p.gives = 2.0
	check(again.call(p, Vector2(8.0, most - 2.0), 0.4), "or what the ladder can free: %s" % p.why)
	# Refused by the main thread, its offers sat out.
	for left: Array in [[0.2, false], [0.9, false], [1.2, true]]:
		p = Quality.People.new()
		_settle(p, Vector2(2.0, most - left[0]))
		p.admit("f", line)
		for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
			p.probe(Vector2(0.1, 2.0), true)
		check(p.trial == null and p._files.f.main_refused, "the main thread refuses it: %s" % p.why)
		p._files.f.sits = 0
		check(again.call(p, Vector2(2.0, most - left[0]), 0.4) == left[1], "with %.1f ms left for its 2.0 it is read again only where that makes the refresh and half of it is free: %s" % [left[0], p.why])
	# Refused by two dear frames at the second rung, wider than it stands.
	p = Quality.People.new()
	_settle(p, Vector2(8.0, most - 2.0))
	p.admit("f", line, Vector2.ZERO, false, 0.4)
	for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
		p.probe(Vector2(0.4, 0.5), true)
	for i in Quality.People.DEAR_FRAMES:
		p.probe(Vector2(10.0, 0.5), true)
	check(p.trial == null and p._files.f.taken_width == 0.5, "refused at the second rung: %s" % p.why)
	check(not again.call(p, Vector2(7.7, most - 2.0), 0.4), "it has not gone further off: %s" % p.why)
	# Reckoned past the period at the whole width, drawn well inside it.
	p = Quality.People.new()
	_settle(p, Vector2(8.0, most - 2.0))
	p.admit("f", line, Vector2.ZERO, true)
	for at: float in [0.5, 2.0]:
		for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
			if p.trial != null:
				p.probe(Vector2(at, 0.5), true)
	check(p.trial == null and p._files.f.taken.x > 5.0 and p._files.f.sits == Quality.People.RETRY, "one only reckoned that dear waits %d offers: %s" % [p._files.f.sits, p.why])
	# The wearer's own body is refused by the median of the main thread's time.
	p = Quality.People.new()
	_settle(p, Vector2(2.0, most - 2.7))
	p.admit("f", line, Vector2.ZERO, true)
	for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
		if p.trial != null:
			p.probe(Vector2(0.1, 2.5 if i % 8 == 0 else 3.2), true)
	check(p.trial == null and p._files.f.main_refused, "a wearer's own body is refused by the main thread: %s" % p.why)
	check(again.call(p, Vector2(2.0, most - 6.7), 1.0, true), "and read again as that thread frees: %s" % p.why)


func _a_figure_gone_further_off_is_tried_again() -> void:
	var f := Quality.People.File.new()
	f.refuse(Vector2(9.0, 1.0), 0.9, 1, Quality.People.Read.SCENE)
	f.from = 0.9
	f.sit_out(Quality.People.RETRY_MAX, true)
	var room := Vector2(5.0, 5.0)
	check(not f.goes_early(0.9, 1, room, room), "where it stood it waits")
	check(f.goes_early(0.3, 1, room, room) and f.goes_early(0.3, 0, room, room), "at a third of the width it may fit, the ladder climbed back too")
	check(not f.goes_early(0.9, 0, Vector2(20.0, 5.0), room), "where it stood a dearer step reads nothing new")


func _settle(p: Quality.People, ms: Vector2) -> void:
	for i in Quality.People.FRAMES + 1:
		p.measure(ms)


func _a_dearer_second_reading_brings_no_early_retry() -> void:
	var f := Quality.People.File.new()
	f.refuse(Vector2(1.0, 0.0), 1.0, 0, Quality.People.Read.SCENE)
	f.refuse(Vector2(2.0, 0.0), 1.0, 0, Quality.People.Read.SCENE)
	f.sit_out(Quality.People.RETRY, true)
	check(f.agreed and f.least(1.0, 0, false).x == 1.0 and not f.goes_early(1.0, 0, Vector2(1.5, 1.0)) and f.goes_early(1.0, 0, Vector2(2.0, 1.0)), "held out by the lower of two readings, it goes before its offers are out only where the last fits")


func _the_wearers_own_body_is_held_to_what_it_mostly_takes() -> void:
	var line := 10.0
	var p := Quality.People.new()
	for i in Quality.People.FRAMES + 1:
		p.measure(Vector2(2.0, line * Quality.People.MAIN - Quality.People.SLACK - 2.0))
	p.admit("me#own", line, Vector2.ZERO, true)
	for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
		if p.trial != null:
			p.probe(Vector2(0.1, 1.5 if i % 8 == 7 else 6.0), true)
	check(p.trial == null and p.held_out("me", true)[0][2] == 6.0, "no frame in the scene judges it, so its lowest does not either: %s" % p.why)


func _a_price_and_a_refusal_are_kept_apart() -> void:
	var line := 1000.0 / 72.0 * Quality.Governor.LINE
	var settle := func(of: Quality.People, ms: Vector2) -> void:
		for i in Quality.People.FRAMES + 1:
			of.measure(ms)
	var p := Quality.People.new()
	settle.call(p, Vector2(line - 2.0, 0.0))
	_let_in(p, "f", line)
	p.trial.width = 0.5
	_try(p, line - 1.5, Quality.Map.TRIAL_FRAMES)
	settle.call(p, Vector2(line - 1.5, 0.0))
	check(p.admit("f", line, Vector2.ZERO, false, 0.6) and p.trial == null, "a figure a little nearer is let in by the price")
	settle.call(p, Vector2(line - 1.5, 0.0))
	check(p.admit("f", line, Vector2.ZERO, false, 1.0) and p.trial.shown, "one much nearer is measured")
	_try(p, line + 1.0, Quality.Map.TRIAL_FRAMES)
	settle.call(p, Vector2(line + 0.8, 0.0))
	check(is_equal_approx(p.cost("f").x, 0.5) and p.held_out("f", false)[0][1] == 0.2, "a refusal its later frames lower leaves the price: %s, %s" % [p.cost("f"), p.held_out("f", false)])
	p = Quality.People.new()
	settle.call(p, Vector2(5.0, 0.0))
	_let_in(p, "f", 10.0)
	_try(p, 11.5, Quality.Map.TRIAL_FRAMES)
	settle.call(p, Vector2(3.0, 0.0))
	check(p.held_out("f", false)[0][1] == 6.5, "cheaper frames after it raise nothing: %s" % [p.held_out("f", false)])
	p.admit("f", 9.0)
	check(p.held_out("f", false)[0][3] == 6.0, "the headroom named is the last it was held to: %s" % [p.held_out("f", false)])
	p = Quality.People.new()
	settle.call(p, Vector2(5.0, 0.0))
	_let_in(p, "f", 10.0)
	for i in Quality.People.FRAMES * 2 + 1:
		p.measure(Vector2(5.0, 0.0))
	_try(p, 11.5, Quality.Map.TRIAL_FRAMES)
	check(p.trial == null and p._files.f.read == Quality.People.Read.OFF_VIEW and is_equal_approx(p._files.f.ms.x, 0.1) and p.held_out("f", false)[0][5] == "in the scene", "refused long after it was offered it keeps the price it had off the view: %s" % p.why)
	p = Quality.People.new()
	settle.call(p, Vector2(8.0, 4.0))
	p.admit("mine", line, Vector2.ZERO, true)
	for i in 2:
		p.probe(Vector2(4.0, 1.0), true)
	check(p.trial != null, "a wearer's own body is held to the GPU's headroom past three times over before two frames refuse it: %s" % p.why)
	p = Quality.People.new()
	settle.call(p, Vector2(8.0, 4.0))
	p.admit("mine", line, Vector2.ZERO, true)
	for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
		p.probe(Vector2(1.5, 2.0), true)
	_clean(p)
	p.admit("mine", line, Vector2.ZERO, true)
	settle.call(p, Vector2(8.0, 4.0))
	check(p.admit("mine", line, Vector2.ZERO, true) and is_equal_approx(p._headroom(line).x, line - 8.0), "its GPU's time is held by the frames as they look at it, not charged again: %s" % p._headroom(line))
	p = Quality.People.new()
	settle.call(p, Vector2(2.0, line * Quality.People.MAIN - Quality.People.SLACK - 1.0))
	p.admit("mine", line, Vector2(0.0, 3.0), true)
	for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
		p.probe(Vector2(1.0, 3.5), true)
	_clean(p)
	check(p.trial != null and not p.trial.off_view(), "own body off the view")
	check(not p.admit("mine", line, Vector2.ZERO, true) and p.trial == null and p.judged("mine"), "offered with less freed than it was read for, it is refused: %s" % p.why)
	p = Quality.People.new()
	settle.call(p, Vector2(line - 0.5, 0.0))
	p.gives = 3.0
	p.admit("f", line)
	for r in 2:
		_off(p, 1.5, Quality.Map.TRIAL_FRAMES)
	for i in Quality.People.PATIENCE - 10:
		p.measure(Vector2(line - 0.5, 0.0))
	check(not p.admit("f", line) and p.wants > 0.0, "a file asks for its step late in its wait")
	settle.call(p, Vector2(line - 2.0, 0.0))
	check(p.trial != null and p.admit("f", line), "and is waited for afresh: %s" % p.why)


func _a_step_given_way_is_climbed_back_as_a_files() -> void:
	var g := Quality.Governor.new(Quality.ladder.size() - 1, Quality.popping(), 0, Quality.shares(false), Quality.idle(false))
	_feed(g, BUDGET * 0.7, 72 * 3)
	g._cost[1] = 1.0
	check(is_equal_approx(g.freed(1), BUDGET * 0.35), "a step whose saving was measured frees that: %f" % g.freed(1))
	g.give_way(1.0, Quality.for_files)
	check(g._file_since, "a step given way to a file is climbed back as one")


func _a_figure_is_priced_where_it_stands() -> void:
	var q := Quality.new(func() -> float: return 72.0, null, Flora.new(Terrain.new(), Ground.new()))
	q.view = SubViewport.new()
	q.view.size = Vector2i(800, 800)
	q.view.own_world_3d = true
	root.add_child(q.view)
	var camera := Camera3D.new()
	camera.fov = 90.0
	q.view.add_child(camera)
	camera.make_current()
	var read := Avatar.Worn.new()
	for of in ["packed", "humanoid", "eye"]:
		read.set(of, Avatar.built_in(0).get(of))
	var a := Avatar.drawn(Avatar.built_in(0), Color.WHITE, "f", null)
	q.view.add_child(a)
	await process_frame
	var tall := a.eye_height
	var place := func(z: float) -> void: a.global_position = Vector3(0, tall * 0.2, z) - a.eyes.origin
	place.call(-3.0 * tall)
	check(is_equal_approx(q._width(a), 0.1), "a figure three times its height off stands a tenth of the view wide: %f" % q._width(a))
	check(q._whole_in_view(a), "and whole in it")
	for i in Quality.People.FRAMES:
		q.people.measure(Vector2(8.0, 0.0))
	q.governor._average = 8.0
	q.governor.level = 0
	q.way("f", read, a)
	check(q.governor.level == Quality.for_files and is_equal_approx(q.people.trial.width, 0.1), "it is given the step and priced at that width: %d, %f" % [q.governor.level, q.people.trial.width])
	q.governor._average = 8.0
	q.governor.level = 0
	q.people.trial = null
	q.people._files.clear()
	place.call(3.0 * tall)
	q.way("f", read, a)
	check(q.people.gives == 0.0, "one behind the view is offered none: %f" % q.people.gives)
	q.people.trial = null
	a.way = Avatar.Way.new("f#plain", read, true)
	q.people._files = _priced({"f": Vector2(q.budget_ms * Quality.Governor.LINE - 8.0 + 0.5, 0.0), "f#plain": Vector2(1.0, 0.0)})
	check(q.dearer(a, read) == null and "measured of a headroom" not in q.people.why, "nor frees the GPU's time it does not take: %s" % q.people.why)
	a.way = null
	place.call(-3.0 * tall)
	q.people.trial = null
	q.people._files.clear()
	q.governor.level = 0
	q.governor._average = 8.0
	q.people._let_in.clear()
	var f := Quality.People.File.new()
	f.reads_off(Vector2(3.6, 0.0), 0.0, 0.1, 0, true)
	q.people._files["f"] = f
	q.admit(Avatar.Way.new("f", read, false), Vector2.ZERO, a)
	check(q.governor.level > 0 and q.people.wants == 0.0, "a step asked for is taken once: %d, %f, %s" % [q.governor.level, q.people.wants, q.people.why])
	q.people.trial = Quality.People.Trial.new("f", Vector2.ONE, Vector2.ZERO)
	q.people.trial.rung = 2
	q.people.trial.shown = true
	q.people.trial.limit = Vector2(100.0, 100.0)
	q._watched = a
	q._watched_under = [q.step(), q.map.on]
	q._warm = Quality.WARMUP_S + 1.0
	q._primed = q._priming.size() * Quality.PRIME_FRAMES
	q.standing = func() -> bool: return true
	q.all_drawn = func() -> bool: return true
	q.frame(8.0, DT)
	check(q.people.trial != null and is_equal_approx(q.people.trial.width, 0.1), "a file is priced at the width its figure stands at as it is measured")
	q._flora.free()
	q.view.free()
	q.free()


func _a_file_waits_for_both_its_figures() -> void:
	var q := Quality.new(func() -> float: return 72.0, null, Flora.new(Terrain.new(), Ground.new()))
	root.add_child(q)
	q.view = SubViewport.new()
	q.view.size = Vector2i(800, 600)
	q.pin = Quality.START
	q._warm = Quality.WARMUP_S + 1.0
	q._primed = q._priming.size() * Quality.PRIME_FRAMES
	var read := Avatar.Worn.new()
	for of in ["packed", "humanoid", "eye"]:
		read.set(of, Avatar.built_in(0).get(of))
	for i in Quality.People.FRAMES:
		q.people.measure(Vector2(8.0, 0.0))
	q.admit(Avatar.Way.new("file", read, false))
	var n := 0
	while q._off_view == null and n < 20000:
		n += 1
		q.frame(8.0 + 0.001 * (n % 2), DT)
		OS.delay_msec(1)
	check(q._off_view != null and read.prepared.size() == 1, "a file is drawn off the view once two figures of it are built: %d" % read.prepared.size())
	q.view.free()
	q._flora.free()
	q.free()


func _a_file_asks_for_a_step_once_a_measuring() -> void:
	var line := BUDGET * Quality.Governor.LINE
	var p := Quality.People.new()
	var settle := func(ms: float) -> void:
		for i in Quality.People.FRAMES + 1:
			p.measure(Vector2(ms, 0.0))
	settle.call(line - 0.5)
	p.gives = 3.0
	p.admit("f", line)
	for r in 2:
		_off(p, 1.5, Quality.Map.TRIAL_FRAMES)
	_clean(p)
	check(not p.admit("f", line) and p.wants > 0.0 and p._files.f.asked, "a file past the headroom asks for a step: %s" % p.why)
	p.wants = 0.0
	p.gives = 0.0
	settle.call(line + 1.0)
	check(not p.admit("f", line) and p.trial == null and p._files.f.sits > 0, "refused after the step it had, it sits out its offers: %s" % p.why)
	var asks := 0
	for n in Quality.People.RETRY - 2:
		settle.call(line - 0.5)
		p.gives = 3.0
		p.admit("f", line)
		asks += int(p.wants > 0.0)
		p.wants = 0.0
	check(asks == 0, "asking for no step meanwhile: %d" % asks)


func _offers_sat_out_stop_doubling() -> void:
	var f := Quality.People.File.new()
	for i in 20:
		f.sit_out(1, false)
	check(f.sits == Quality.People.RETRY_MAX, "a file that never fits is still offered every %d offers, not %d" % [Quality.People.RETRY_MAX, f.sits])


func _a_step_gives_way_to_a_file() -> void:
	var line := BUDGET * Quality.Governor.LINE
	check(Quality.for_files < Quality.START and Quality.ladder[Quality.for_files].render_scale == 1.0 and Quality.ladder[Quality.for_files + 1].render_scale < 1.0, "a file takes the ladder down as far as the eyes keep every pixel, step %d" % Quality.for_files)
	var p := Quality.People.new()
	for i in Quality.People.FRAMES:
		p.measure(Vector2(line - 0.5, 0.0))
	p.gives = 3.0
	check(not p.admit("f", line) and p.trial != null and p.trial.off_view() and p.wants == 3.0, "a file is priced against what the ladder can free, which it gives before the file is drawn off the view: %.2f, %s" % [p.wants, p.why])
	p.wants = 0.0
	var again := Quality.People.new()
	for i in Quality.People.FRAMES:
		again.measure(Vector2(line - 0.5, 0.0))
	again.gives = 3.0
	again._files["read"] = Quality.People.File.new()
	again._files.read.reads_off(Vector2(1.5, 0.0), 0.0, 1.0, 0, false)
	check(not again.admit("read", line) and is_equal_approx(again.wants, 1.0), "one read off the view before asks for what it took there: %.2f, %s" % [again.wants, again.why])
	again.trial = null
	again.wants = 0.0
	again._files["main"] = Quality.People.File.new()
	again._files.main.reads_off(Vector2(1.5, 1.0), 1.0, 1.0, 0, false)
	again._files.main.refuse(Vector2(1.5, 1.0), 1.0, 0, Quality.People.Read.PART, true)
	check(not again.admit("main", line) and again.trial != null and again.wants == 0.0, "one the main thread refused asks for no step, which would not free it: %.2f, %s" % [again.wants, again.why])
	again.trial = null
	again.gives = 0.3
	check(not again.admit("roomy", line) and again.trial != null and again.wants == 0.0, "nor one that has more room than the ladder can give: %.2f, %s" % [again.wants, again.why])
	again.gives = 3.0
	again.trial = null
	check(not again.admit("mine", line, Vector2.ZERO, true) and again.trial != null and again.wants == 0.0, "the wearer's own body asks for none: %.2f" % again.wants)
	for r in 2:
		_off(p, 1.5, Quality.Map.TRIAL_FRAMES)
	_clean(p)
	check(not p.admit("f", line) and is_equal_approx(p.wants, 1.0) and p.trial != null and not p.trial.shown, "one past the headroom but not past that asks for the step: %s" % p.why)
	check(not p.admit("f", line) and "held" in p.why, "and is not offered to frames drawn over it: %s" % p.why)
	p.wants = 0.0
	p.gives = 0.5
	for i in Quality.People.FRAMES:
		p.measure(Vector2(line - 2.5, 0.0))
	check(p.admit("f", line) and p.trial.shown, "then is drawn in the room it made: %s" % p.why)
	_try(p, line - 1.0, Quality.Map.TRIAL_FRAMES)
	check(is_equal_approx(p.cost("f").x, 1.5), "and stays: %s" % p.why)
	for i in Quality.People.FRAMES * 2:
		p.measure(Vector2(line - 1.0, 0.0))
	p.gives = 2.0
	check(not p.admit("f", line) and is_equal_approx(p.wants, 0.5), "a second figure of it asks for a step too: %s" % p.why)
	p.wants = 0.0
	for i in Quality.People.FRAMES:
		p.measure(Vector2(line - 1.0, 0.0))
	check(p.admit("f", line) and p.trial.shown and p.wants == 0.0, "once: where that made no room its frames decide: %s" % p.why)
	p.abandon("")
	for i in Quality.People.FRAMES * 3:
		p.measure(Vector2(line - 0.5, 0.0))
	p.gives = 0.5
	check(not p.admit("f", line) and p.wants == 0.0 and p.trial == null, "one that no step makes room for takes none: %s" % p.why)
	p.gives = 3.0
	p._files.f.ms.y = 100.0
	check(p.admit("f", line) and p.wants == 0.0, "nor does one the main thread has no room for: %s" % p.why)
	p.abandon("")
	var g := Quality.Governor.new(Quality.ladder.size() - 1, Quality.popping(), 0, Quality.shares(false), Quality.idle(false))
	_feed(g, BUDGET * 0.7, 72 * 3)
	check(is_equal_approx(g.freed(1), BUDGET * 0.7 * (1.0 - 1.0 / 1.37)), "a step frees its share until measured, %.2f ms" % g.freed(1))
	g.give_way(1.0, Quality.for_files)
	check(g.level == 1, "the first step that frees enough is taken, not %d" % g.level)
	check(_feed_until(g, BUDGET * 0.7 / 1.37, 72 * 10, 0) == 0, "and climbed back within 10 s where the file left room, not held at %d" % g.level)
	_feed(g, BUDGET * 0.7, 72 * 3)
	g.give_way(BUDGET * 0.25, Quality.for_files)
	check(g.level == 3, "past a step that changes nothing here, to %d" % g.level)
	check(_feed(g, BUDGET * 0.75, 72 * 60) == 3, "and kept while the file fills it, not %d" % g.level)
	g.level = Quality.for_files
	g.give_way(100.0, Quality.for_files)
	check(g.level == Quality.for_files and g.freed(Quality.for_files) == 0.0, "no step past the last for files is taken")


func _a_file_refused_in_the_scene_is_measured_there_again() -> void:
	var line := BUDGET * Quality.Governor.LINE
	var p := Quality.People.new()
	var refused: Array[String] = []
	p.refused.connect(func(key: String, _tried: bool) -> void: refused.append(key))
	var settle := func(cpu: float) -> void:
		for i in Quality.People.FRAMES + 1:
			p.measure(Vector2(2.0, cpu))
	var most := line * Quality.People.MAIN - Quality.People.SLACK
	settle.call(most - 1.5)
	p.admit("f", line)
	for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
		p.probe(Vector2(0.1, 0.5), true)
	_clean(p)
	p.admit("f", line)
	for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
		p.measure(Vector2(2.1, most + 0.5), true)
	check(refused == ["f"] and p.cost("f") == Vector2.ZERO, "a file whose frames in the scene pass the line is refused: %s" % p.why)
	var h: Array = p.held_out("f", false)
	check(h.size() == 1 and h[0][2] == 2.0 and h[0][4] == 1.5 and h[0][5] == "in the scene", "and named with what it took there and the headroom: %s" % [h])
	check(p.held_out("f", true).is_empty() and p.held_out("g", false).is_empty(), "under its own read alone")
	var offers := func(cpu: float) -> int:
		for n in 200:
			settle.call(cpu)
			if p.admit("f", line):
				return n + 1
		return -1
	var first: int = offers.call(most - 1.5)
	check(first >= Quality.People.RETRY and first <= Quality.People.RETRY + 2, "it sits out offers that would not hold that, and is then measured there again: %d" % first)
	for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
		p.measure(Vector2(2.1, most + 0.5), true)
	var second: int = offers.call(most - 1.5)
	check(second == -1 and refused.size() == 2, "and refused there again is held out while the main thread has less than it took both times: %d" % second)
	p.step = 5
	check(offers.call(most - 1.5) == -1, "at every step, as none frees that thread: %s" % p.why)
	p.step = 0
	check(offers.call(most - 2.5) <= 2, "but at once where the headroom holds what it took: %s" % p.why)
	for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
		p.measure(Vector2(2.1, most - 1.0), true)
	check(p.trial == null and p.cost("f").is_equal_approx(Vector2(0.1, 1.5)) and p.held_out("f", false).is_empty(), "and stays once its frames hold the line: %s" % p.why)


func _a_file_past_the_headroom_off_the_view_is_never_drawn_in_it() -> void:
	var line := 1000.0 / 72.0 * Quality.Governor.LINE
	var p := Quality.People.new()
	var refused: Array[String] = []
	var reopened := [0]
	p.refused.connect(func(key: String, _tried: bool) -> void: refused.append(key))
	p.reopened.connect(func() -> void: reopened[0] += 1)
	for i in Quality.People.FRAMES:
		p.measure(Vector2(10.0, 0.0))
	var offers: int = reopened[0]
	check(not p.admit("dear", line) and p.trial.key == "dear" and p.trial.off_view(), "an unmeasured file is first drawn off the view, its figure standing in: %s" % p.why)
	check(not p.admit("dear", line) and not p.admit("other", line), "and neither it nor another is drawn in view meanwhile: %s" % p.why)
	_off(p, 0.3, Quality.Map.TRIAL_FRAMES - 1)
	p.probe(Vector2(9.0, 0.0), false)
	_off(p, 0.3, Quality.Map.TRIAL_FRAMES - 1)
	check(p.trial.rung == 0, "a frame off the view that skips a draw starts the rung over")
	p.probe(Vector2(0.3, 0.0), true)
	check(p.trial.rung == 1 and refused.is_empty(), "a rung within the headroom passes to the next: %s" % p.why)
	_off(p, 0.3, Quality.Map.TRIAL_FRAMES)
	check(p._files.dear.read == Quality.People.Read.OFF_VIEW, "priced from both rungs")
	p.abandon("")
	p._files.clear()
	refused.clear()
	for i in Quality.People.FRAMES + 1:
		p.measure(Vector2(10.0, 0.0))
	offers = reopened[0]
	p.admit("dear", line)
	_off(p, 3.5, Quality.Map.TRIAL_FRAMES)
	check(p.trial == null and refused == ["dear"] and reopened[0] == offers and p._files.dear.read == Quality.People.Read.PART, "past three times the headroom at a rung it is refused before the view draws it: %s" % p.why)
	check("3.50 ms" in p.why and "a headroom of 1.11 ms" in p.why, "priced at what that rung took against the headroom: %s" % p.why)
	for i in Quality.People.FRAMES + 1:
		p.measure(Vector2(10.0, 0.0))
	check(not p.admit("dear", line) and "for 1.17 ms of GPU" in p.why, "it is not tried again while the headroom is under a third of what the rung took: %s" % p.why)
	for i in Quality.People.FRAMES:
		p.measure(Vector2(9.5, 0.0))
	check(not p.admit("dear", line) and p.trial != null and p.trial.rung == 0, "it is tried again once the headroom passes it: %s" % p.why)
	offers = reopened[0]
	for r in 2 - 1:
		_off(p, 0.8, Quality.Map.TRIAL_FRAMES)
	check(p.trial.off_view() and reopened[0] == offers, "it reaches the view only through every rung")
	_off(p, 0.8, Quality.Map.TRIAL_FRAMES)
	for i in Quality.People.FRAMES - 1:
		p.measure(Vector2(12.0 if i == 0 else 9.5, 0.0))
	check(not p.admit("dear", line) and p.trial != null and reopened[0] == offers, "the frames it was drawn beside price and refuse nothing: %s" % p.why)
	p.measure(Vector2(9.5, 0.0))
	check(not p.trial.off_view() and reopened[0] == offers + 1, "within the headroom at the full width its figures are offered again, once a window holds none of them: %s" % p.why)
	check(not p.admit("other", line), "another stays held while it waits to be drawn in view: %s" % p.why)
	check(p.admit("dear", line) and p.trial.shown, "and one of its figures is drawn in view to be measured: %s" % p.why)
	check(not p.admit("dear", line), "only one: %s" % p.why)
	_try(p, 10.4, Quality.Map.TRIAL_FRAMES)
	check(p.trial == null and refused == ["dear"] and "0.90 ms" in p.why, "in view it is priced by its frames there: %s" % p.why)
	for i in Quality.People.FRAMES:
		p.measure(Vector2(10.0, 0.0))
	check(not p.admit("next", line) and p.trial.off_view(), "the next file goes off the view first: %s" % p.why)
	_off(p, 0.1, Quality.Map.TRIAL_FRAMES)
	for i in Quality.People.PATIENCE + 1:
		p.measure(Vector2(10.0, 0.0))
	check(p.trial == null and refused.back() == "next", "a file no figure takes off the view is left unmeasured: %s" % p.why)
	for i in Quality.People.FRAMES * 3:
		p.measure(Vector2(10.0, 0.0))
	check(not p.admit("compiling", line) and p.trial.off_view(), "another goes off the view: %s" % p.why)
	for i in Quality.People.COMPILING / Quality.People.EVERY + Quality.People.PATIENCE - 1:
		p.probe(Vector2(0.1, 0.0), false)
		p.measure(Vector2(10.0, 0.0))
	check(p.trial != null, "one whose pipelines compile there is waited for: %s" % p.why)
	p.probe(Vector2(0.1, 0.0), false)
	p.measure(Vector2(10.0, 0.0))
	check(p.trial == null and refused.back() == "compiling", "but not without end: %s" % p.why)


func _a_file_still_compiling_in_the_scene_is_not_priced() -> void:
	var line := 10.0
	var p := Quality.People.new()
	for i in Quality.People.FRAMES + 1:
		p.measure(Vector2(line - 4.0, 0.0))
	_let_in(p, "f", line)
	check(p.trial != null and p.trial.shown, "a file is let in to the scene: %s" % p.why)
	for i in Quality.People.COMPILING + Quality.People.PATIENCE:
		p.measure(Vector2(line - 3.0, 0.0), false, true)
	check(p.trial != null and p.trial.shown, "one with draws left out as it stands in view is waited for: %s" % p.why)
	p.measure(Vector2(line - 3.0, 0.0), false, true)
	check(p.trial == null and p.cost("f") == Vector2.ZERO and p._files.f.held, "and held out unpriced, not let in by what it took off the view: %s" % p.why)
	var away := Quality.People.new()
	for i in Quality.People.FRAMES + 1:
		away.measure(Vector2(line - 4.0, 0.0))
	_let_in(away, "f", line)
	for i in Quality.People.COMPILING:
		away.measure(Vector2(line - 3.0, 0.0), false, true)
	for i in Quality.People.PATIENCE + 1:
		away.measure(Vector2(line - 4.0, 0.0))
	check(away.trial == null and away.cost("f") == Vector2.ZERO, "nor once the view turns off it, never drawn whole: %s" % away.why)
	var glimpsed := Quality.People.new()
	for i in Quality.People.FRAMES + 1:
		glimpsed.measure(Vector2(line - 4.0, 0.0))
	_let_in(glimpsed, "f", line)
	glimpsed.measure(Vector2(line - 4.0, 0.0), true)
	for i in Quality.People.COMPILING + Quality.People.PATIENCE + 1:
		glimpsed.measure(Vector2(line - 3.0, 0.0), false, true)
	check(glimpsed.trial == null and glimpsed.cost("f") == Vector2.ZERO, "nor by one whole frame as the view turned to it: %s" % glimpsed.why)
	var empty := Quality.People.new()
	for i in Quality.People.FRAMES + 1:
		empty.measure(Vector2(line - 4.0, 0.0))
	empty.admit("f", line)
	for r in 2:
		for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
			empty.probe(Vector2(0.1, 0.1 if i == 9 else 2.0), true)
	check(is_equal_approx(empty._files.f.off.y, 2.0), "one reading of a frame without it is not the least it takes of the main thread: %s" % empty._files.f.off)
	var seldom := Quality.People.new()
	for i in Quality.People.FRAMES + 1:
		seldom.measure(Vector2(line - 4.0, 0.0))
	_let_in(seldom, "f", line)
	for i in Quality.People.PATIENCE * 2:
		seldom.measure(Vector2(line - 4.0, 0.0), false, i % 100 == 0)
	check(seldom.trial == null, "glimpsed now and then, it is not waited for anew each time")
	var late := Quality.People.new()
	for i in Quality.People.FRAMES + 1:
		late.measure(Vector2(line - 4.0, 0.0))
	_let_in(late, "f", line)
	for i in Quality.People.COMPILING + Quality.People.PATIENCE - Quality.Map.SETTLE_FRAMES - 2:
		late.measure(Vector2(line - 3.0, 0.0), false, true)
	for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
		late.measure(Vector2(line - 3.0, 0.0), true)
	check(late.trial == null and is_equal_approx(late.cost("f").x, 1.0), "one whole at the last has the frames it is read in: %s" % late.why)


func _a_file_is_drawn_off_the_view_while_its_figure_stands_in() -> void:
	var terrain := Terrain.new()
	var flora := Flora.new(terrain, Ground.new())
	root.add_child(flora)
	var q := Quality.new(func() -> float: return 72.0, null, flora)
	root.add_child(q)
	q.view = SubViewport.new()
	q.view.size = Vector2i(800, 600)
	q.pin = Quality.START
	var now := [0]
	q.clock = func() -> int: return now[0]
	var run := func(frames: int) -> void:
		for i in frames:
			now[0] += int(1e6 / 72.0)
			q.frame(8.0 + 0.001 * (i % 2), DT)
	run.call(int((Quality.WARMUP_S + 1.0) * 72))
	var read := Avatar.Worn.new()
	for of in ["packed", "humanoid", "eye"]:
		read.set(of, Avatar.built_in(0).get(of))
	check(not q.admit(Avatar.Way.new("file", read, false)) and q.people.trial != null and q.people.trial.off_view(), "an unmeasured file stands in while it is drawn off the view: %s" % q.people.why)
	run.call(1)
	check(q._off_view == null and read.prepared.is_empty(), "nothing is drawn off the view, nor built between frames, until its figures are built")
	while not read.ready(q._off_way, 2):
		OS.delay_msec(1)
	run.call(Quality.People.FRAMES)
	check(read.prepared.size() == 1, "one figure is drawn off the view and one kept for in it")
	check(read.ready(q._off_way) and not read.ready(Avatar.Way.new("file", read, true)), "a figure built to be drawn whole is none to be drawn plain")
	check(q.people.trial != null and q.people.trial.off_view(), "with no figure of it drawn whole in view its measuring goes on: %s" % q.people.why)
	check(q._off_view != null and q._off_view.size == Vector2i(Vector2(800, 600) * q.view.scaling_3d_scale * Quality.People.WIDTHS[0]), "drawn at its first rung's share of the eye's width: %s" % [q._off_view.size if q._off_view != null else null])
	check(not q._off_avatar.visible, "a view not yet timed empty is drawn empty first")
	q._empty_frames.append(Vector2.ONE)
	q.view.msaa_3d = Viewport.MSAA_8X
	run.call(2)
	check(q._empty_frames.is_empty() and q._off_view.msaa_3d == Viewport.MSAA_8X, "a step that changes what the view is drawn under times it empty afresh")
	q._empty[[q._off_view.size, Viewport.MSAA_4X, false]] = Vector2.ONE
	q.view.msaa_3d = Viewport.MSAA_4X
	run.call(2)
	check(q._off_avatar.visible, "one already timed empty shows the figure at once")
	q.governor.level = q.pin
	q.pin = -1
	var over := func() -> void:
		for i in 10:
			now[0] += int(1e6 / 36.0)
			q.frame(q.budget_ms * 1.1 + 0.001 * (i % 2), DT * 2.0)
	over.call()
	check(q._off_view != null and q.governor.level > Quality.START, "a scene past the line while a file is drawn off the view takes a step")
	var risen := [0.0]
	var calm := func() -> void:
		for i in int(Quality.Governor.CALM_SECONDS * 4.0 * 72.0):
			q.people.trial.waited = 0
			now[0] += int(1e6 / 72.0)
			var was := q.governor.level
			q.frame(2.0 + 0.001 * (i % 2), DT)
			risen[0] += q.governor.rise if q.governor.level < was else 0.0
	var room := q.people.trial.room.x
	calm.call()
	check(q._off_view != null and q.governor.level == Quality.START, "the way back from it goes before the file, not held at %d" % q.governor.level)
	check(q.spells.size() == 1 and q.spells[0].down().is_empty() and q.governor.spell_over == null, "and the fall is handed to the record once, not %d times" % q.spells.size())
	check(is_equal_approx(q.people.trial.room.x, room - risen[0]) and risen[0] > 0.0, "and takes its part of the room: %.2f ms left of %.2f, %.2f taken" % [q.people.trial.room.x, room, risen[0]])
	q.governor = _governed_at(Quality.START)
	calm.call()
	check(q._off_view != null and q.governor.level == Quality.START, "no other step is climbed to in the room it is measured in, not to %d" % q.governor.level)
	q.pin = Quality.START
	run.call(1)
	var drawn := 0
	for i in Quality.People.EVERY * 5:
		now[0] += int(1e6 / 72.0)
		q.frame(8.01 + 0.001 * (i % 2), DT)
		drawn += int(q._off_camera.cull_mask != 0)
	q._off_avatar.visible = true
	q.people.trial.start_over()
	q._empty[q._off_under] = Vector2.ZERO
	q.people.trial.settle = 0
	for n in 2:
		while q._off_since != 0:
			q._read_off_view(Vector2(q._off_ms, 0.0), true)
		var had: int = q.people.trial.frames.size()
		var skipped: int = q.people.trial.skipped
		# The engine tells of the frame that showed it in the next, and the timer reads it two later.
		for read_ms: Array in [[0.02, n == 0], [0.03, n != 0], [0.9, n != 0], [0.04, n != 0]]:
			q._read_off_view(Vector2(read_ms[0] + n * 0.001, 0.0), read_ms[1])
		if n == 0:
			check(q.people.trial.frames.size() == had + 1 and is_equal_approx(q.people.trial.frames[-1].x, 0.9) and q.people.trial.skipped == skipped, "a frame that shows it is read as the dearest until the next, whole by the frame after it: %s" % q.people.trial.frames)
		else:
			check(q.people.trial.frames.is_empty() and q.people.trial.skipped == skipped + Quality.People.EVERY, "and one that left a draw out as such: %s" % q.people.trial.frames)
	check(not q._off_avatar.is_processing(), "nor does it move by itself")
	q._off_avatar.visible = true
	var ran := 0
	for i in Quality.People.EVERY * 5:
		q._off_avatar._evaluated = false
		q._read_off_view(Vector2(q._off_ms, 0.0), true)
		ran += int(q._off_avatar._evaluated)
	check(ran == 5, "it is evaluated in the frames that show it: %d of %d" % [ran, Quality.People.EVERY * 5])
	check(drawn == 5, "it is shown there in one frame of %d: %d of %d" % [Quality.People.EVERY, drawn, Quality.People.EVERY * 5])
	for r in 2:
		for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
			q.people.probe(Vector2(0.1, 0.0), true)
	run.call(1)
	check(q._off_view == null, "once it passes every rung nothing is drawn off the view")
	check(q.people._files.file.read == Quality.People.Read.OFF_VIEW and not q.people.judged("file"), "the price reckoned there is kept, a body worn meanwhile staying on until it is let in or held out")
	q.people.abandon("")
	check(q.people.judged("file"), "one timed and left counts as judged, so its wearer is not drawn in it past the headroom")
	q.pin = Quality.START + 1
	run.call(1)
	q.pin = -1
	over.call()
	check(q.governor.level > Quality.START, "frames held up with nothing drawn off the view take a step")
	q.pin = Quality.START + 1
	var small := [Vector2i(100, 75), Viewport.MSAA_4X, true]
	var wide := [Vector2i(800, 600), Viewport.MSAA_4X, true]
	for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
		check(q.less_empty(Vector2(9.0 if i < Quality.Map.SETTLE_FRAMES else 2.0, 0.5), small) == null, "a view not yet timed empty is timed so first, frame %d" % i)
	check(q.less_empty(Vector2(5.0, 0.75), small) == Vector2(3.0, 0.25), "what the view takes empty, past the timer's settling, is no part of a file's price")
	check(q.less_empty(Vector2(1.0, 0.25), small) == Vector2.ZERO, "and a price is never under nothing")
	check(q.less_empty(Vector2(5.0, 0.75), wide) == null, "a wider view is timed empty on its own")
	q.view.free()
	q.free()
	flora.free()


func _a_read_let_go_while_its_figure_is_built_leaves_none() -> void:
	Avatar.reap(true)
	var read := Avatar.Worn.new()
	for of in ["packed", "humanoid", "eye"]:
		read.set(of, Avatar.built_in(0).get(of))
	read.ready()
	read = null
	check(Avatar._going.size() == 1, "the task outlives the read")
	var going := Avatar._going[0]
	while not WorkerThreadPool.is_task_completed(going.task):
		OS.delay_msec(1)
	check(going.built.size() == 1, "and builds its figure")
	var figure := going.built[0]
	going = null
	Avatar.reap(true)
	check(Avatar._going.is_empty() and not is_instance_valid(figure), "and what it built is freed once it ends")


func _dear_frames_refuse_a_file_without_the_median() -> void:
	var line := 1000.0 / 72.0 * Quality.Governor.LINE
	var p := Quality.People.new()
	var refused: Array[String] = []
	p.refused.connect(func(key: String, _tried: bool) -> void: refused.append(key))
	for i in Quality.People.FRAMES:
		p.measure(Vector2(10.0, 0.0))
	p.admit("dear", line)
	p.probe(Vector2(4.0, 0.0), true)
	p.probe(Vector2(3.3, 0.0), true)
	p.probe(Vector2(4.0, 0.0), true)
	check(p.trial != null, "one reading past three times the headroom off the view is not enough")
	check(p.probe(Vector2(4.0, 0.0), true) != "" and p.trial == null and refused == ["dear"], "two in a row refuse it before the timer settles: %s" % p.why)
	check("4.00 ms" in p.why, "at the reading: %s" % p.why)
	for i in Quality.People.FRAMES + 1:
		p.measure(Vector2(10.0, 0.0))
	for i in Quality.People.FRAMES:
		p.measure(Vector2(6.0, 0.0))
	check(not p.admit("dear", line) and p.trial != null, "tried again once the headroom passes it: %s" % p.why)
	for r in 2:
		_off(p, 3.0, Quality.Map.TRIAL_FRAMES)
	for i in Quality.People.FRAMES:
		p.measure(Vector2(10.6, 0.0))
	check(not p.admit("dear", line) and p.trial == null and refused.back() == "dear" and "1.00 ms" in p.why, "a file the headroom no longer holds when it is offered is refused then: %s" % p.why)
	check(not p.admit("dear", line), "and waits for the headroom again: %s" % p.why)
	for i in Quality.People.FRAMES:
		p.measure(Vector2(6.0, 0.0))
	p.admit("spiky", line)
	p.probe(Vector2(16.0, 0.0), true)
	p.probe(Vector2(16.0, 0.0), false)
	p.probe(Vector2(16.0, 0.0), true)
	check(p.trial != null, "a frame that skipped a draw breaks the run of dear readings")


func _a_file_is_held_to_the_main_threads_headroom_too() -> void:
	var line := 1000.0 / 72.0 * Quality.Governor.LINE
	var p := Quality.People.new()
	var refused: Array[String] = []
	p.refused.connect(func(key: String, _tried: bool) -> void: refused.append(key))
	var settle := func(cpu: float) -> void:
		for i in Quality.People.FRAMES + 1:
			p.measure(Vector2(2.0, cpu))
	settle.call(8.0)
	check(not p.admit("busy", line) and p.trial.off_view(), "a file is drawn off the view against both headrooms: %s" % p.why)
	for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
		p.probe(Vector2(0.1, 5.0), true)
	check(p.trial == null and refused == ["busy"], "one whose posing takes more than the main thread has left is refused at the first width, whatever the GPU has: %s" % p.why)
	settle.call(8.0)
	check(not p.admit("busy", line) and p.trial == null, "and is not tried again on the GPU's headroom alone: %s" % p.why)
	settle.call(4.0)
	check(not p.admit("busy", line) and p.trial != null, "but once the main thread's passes what it took: %s" % p.why)
	for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
		p.probe(Vector2(0.1, 5.0), true)
	_clean(p)
	check(p.admit("busy", line), "within both it is measured in view: %s" % p.why)
	for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
		p.measure(Vector2(2.5, 9.0), true)
	check(p.trial == null and p.cost("busy").is_equal_approx(Vector2(0.5, 5.0)) and refused == ["busy"], "and priced in both: %s" % p.why)
	settle.call(4.0)
	p.admit("turned", line)
	for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
		p.probe(Vector2(0.1, 0.5), true)
	_clean(p)
	p.admit("turned", line)
	for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
		p.measure(Vector2(1.0, 3.0), true)
	check(p.trial == null and p.cost("turned").is_equal_approx(Vector2(0.1 / Quality.People.DEAR, 0.5)), "one measured as the view turns to less is still priced at the least it can take: %s" % p.why)
	for behind: Array in [["light", 5.0, 0], ["heavy", 9.8, 1]]:
		settle.call(4.0)
		p.admit(behind[0], line)
		for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
			p.probe(Vector2(0.1, 0.5), true)
		_clean(p)
		p.admit(behind[0], line)
		refused.clear()
		for i in Quality.People.PATIENCE + 1:
			p.measure(Vector2(2.0, behind[1]))
		check(p.trial == null and (p.held_out("heavy", false)[0][2] if behind[2] else p.cost("light").y) == snappedf(behind[1] - 4.0, 0.001) and refused.size() == behind[2], "one that stays out of view is priced at the main thread's time it takes there, and refused past the line: %s" % p.why)
	settle.call(8.0)
	check(not p.admit("edge", line) and p.trial.off_view(), "a file near the line is tried: %s" % p.why)
	for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
		p.probe(Vector2(0.1, 1.0), true)
	settle.call(9.0)
	refused.clear()
	check(not p.admit("edge", line) and p.trial == null and refused == ["edge"], "and refused where the headroom shrank under it meanwhile: %s" % p.why)
	settle.call(9.0)
	check(not p.admit("edge", line) and p.trial == null, "it waits while the headroom is under what it took: %s" % p.why)
	settle.call(8.0)
	check(p.admit("edge", line) and p.trial.shown, "and goes into view once it is not, never off the view again: %s" % p.why)
	p.hold_back("edge")
	check(p.trial == null and p.admit("edge", line) and p.trial.shown, "one whose figure is not built yet gives its turn back and is offered again at once: %s" % p.why)
	p.abandon("")
	refused.clear()
	settle.call(8.0)
	p.admit("wide", line)
	for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
		p.probe(Vector2(0.1, 2.0 if p.trial.rung == 2 - 1 else 1.0), true)
	check(p.trial == null and refused == ["wide"], "a file past the headroom at the last rung alone is refused: %s" % p.why)
	settle.call(7.0)
	check(p.admit("wide", line) and p.trial.shown, "and once the headroom holds it, is measured in view too: %s" % p.why)
	p.abandon("")
	settle.call(9.0)
	check(p.admit("busy", line, Vector2(0.0, 5.0)) and p.trial == null, "a second figure of it is let in by its price in the place of one that frees as much: %s" % p.why)
	check(not p.admit("busy", line), "and otherwise waits for the main thread: %s" % p.why)


func _the_main_threads_time_holds_no_wait() -> void:
	var from := Metrics.thread_ns()
	OS.delay_msec(100)
	var to := Metrics.thread_ns()
	check(from.is_empty() or (to[0] - from[0]) / 1e6 < 50.0, "a wait is none of the time priced")


func _a_wearers_own_file_is_priced_as_they_see_it() -> void:
	var line := 1000.0 / 72.0 * Quality.Governor.LINE
	var p := Quality.People.new()
	for i in Quality.People.FRAMES:
		p.measure(Vector2(8.0, 4.0))
	check(not p.admit("mine", line, Vector2.ZERO, true) and p.trial.off_view(), "a wearer's own file is first drawn off the view: %s" % p.why)
	for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
		p.probe(Vector2(1.5, 2.0), true)
	_clean(p)
	check(p.admit("mine", line, Vector2.ZERO, true) and p.trial == null and p.cost("mine") == Vector2(1.5, 2.0), "and worn at the price that took, never standing whole in view to be measured: %s" % p.why)
	var q := Quality.new(Callable(), null, null)
	q.budget_ms = 1000.0 / 72.0
	var settle := func() -> void:
		for i in Quality.People.FRAMES + 1:
			q.people.measure(Vector2(8.0, 4.0))
	settle.call()
	var worn := Avatar.Worn.new()
	var a := Avatar.new()
	a.source = "mine"
	a.way = q.own_way(worn, "mine")
	check(a.way != null and a.way.key == "mine#own" and q.people.trial.key == "mine#own", "a file put on is worn whole while it is priced: %s" % q.people.why)
	a.core_ms = 2.0
	for i in 2 * (Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES):
		q.people.probe(Vector2(1.5, 2.0), true)
	_clean(q.people)
	check(q.own_way(worn, "mine", a).key == a.way.key and q.people.kept_ms == 1.5, "once priced it stays, its GPU price kept from others for when they look down: %s" % q.people.why)
	settle.call()
	check(is_equal_approx(q.people._headroom(line).x, line - 9.5), "out of the frames' headroom")
	check(_let_in(q.people, "theirs", line), "another player's file is measured in view meanwhile: %s" % q.people.why)
	_try(q.people, 9.2, Quality.Map.TRIAL_FRAMES)
	check(is_equal_approx(q.people.cost("theirs").x, 1.2), "and out of no other file's price: %s" % q.people.why)
	settle.call()
	check(not q.admit(Avatar.Way.new("another", worn, false)) and q.people.trial != null, "another file is being measured")
	var other := Avatar.new()
	check(q.own_way(worn, "mine", other).key == "mine#own", "and one already priced is put on as it was priced all the same: %s" % q.people.why)
	other.free()
	check(is_equal_approx(q.people._headroom(line).y, line * Quality.People.MAIN - Quality.People.SLACK - 4.0 - 2.0), "its main thread's time out of the headroom until the frames hold it")
	q.people.trial.shown = true
	q.own_way(null, "", a)
	check(q.people.trial == null, "and a body changed under a file measured in view ends its measuring: %s" % q.people.why)
	q.people.trial = null
	check(q.own_way(null, "") == null and q.people.kept_ms == 0.0, "and given back with the file off")
	q.people._files = _priced({})
	a.way = q.own_way(worn, "mine")
	q.people._files = {"mine#own": _refused(Vector2(20.0, 0.0))}
	q.people.trial = null
	check(q.own_way(worn, "mine", a).key == "mine#plain#own", "past the headroom it is drawn plain while that is priced")
	q.people._files["mine#plain#own"] = _refused(Vector2(20.0, 0.0))
	q.people.trial = null
	check(q.own_way(worn, "mine", a) == null, "and not at all where no way fits")
	for i in Quality.People.FRAMES * 2:
		q.people.measure(Vector2(8.0, 30.0))
	check(q.own_way(worn, "heavy", a).key == "heavy#own" and q.people.trial != null, "with no headroom left, what it wears is still priced: %s" % q.people.why)
	for i in Quality.Map.SETTLE_FRAMES + Quality.Map.TRIAL_FRAMES:
		if q.people.trial != null:
			q.people.probe(Vector2(1.0, 8.0), true)
	check(q.people.trial == null and q.people.judged("heavy#own"), "and refused: %s" % q.people.why)
	var room := line * Quality.People.MAIN - Quality.People.SLACK - 8.0
	for spikes in [Quality.People.OWN_FRAMES - 1, Quality.People.OWN_FRAMES]:
		p = Quality.People.new()
		for i in Quality.People.FRAMES:
			p.measure(Vector2(8.0, 8.0))
		p.admit("mine#own", line, Vector2.ZERO, true)
		for i in Quality.People.OWN_FRAMES * 3:
			if p.trial != null:
				p.judge_own(room + 1.0 if i % Quality.People.OWN_FRAMES < spikes else room - 0.5)
		check((p.trial == null) == (spikes == Quality.People.OWN_FRAMES), "the body worn refuses its file by the main thread's time alone, and not by a spike: %d, %s" % [spikes, p.why])
	var flora := Flora.new(Terrain.new(), Ground.new())
	root.add_child(flora)
	var own := Quality.new(func() -> float: return 72.0, null, flora)
	root.add_child(own)
	own.view = SubViewport.new()
	own.view.size = Vector2i(800, 600)
	own.governor = _governed_at(1)
	own.budget_ms = BUDGET
	for i in Quality.People.FRAMES:
		own.people.measure(Vector2(6.0, 4.0))
	_feed(own.governor, BUDGET * 0.59, 72 * 12)
	_feed(own.governor, BUDGET * 0.93, 2)
	own.admit(Avatar.Way.new("theirs", Avatar.Worn.new(), false))
	check(own.people.trial == null and own.people.recovering, "a stall's step holds a file's pricing off: %s" % own.people.why)
	own.governor = _governed_at(1)
	var body := Avatar.new()
	var read := Avatar.Worn.new()
	for of in ["packed", "humanoid", "eye"]:
		read.set(of, Avatar.built_in(0).get(of))
	body.way = own.own_way(read, "dear")
	body.core_ms = 20.0
	own.own = body
	own._warm = Quality.WARMUP_S + 1.0
	own._primed = 1 << 20
	for i in Quality.People.OWN_FRAMES:
		check(own.people.trial != null, "the wearer's own is judged by its time over more than %d frames" % i)
		own.frame(6.0 + 0.001 * (i % 2), DT)
	check(own.people.trial == null, "which each frame it is worn reads: %s" % own.people.why)
	body.free()
	own.view.free()
	own.free()
	flora.free()
	check(p.held_out("mine", true)[0][2] > room, "held out by what that took: %s" % [p.held_out("mine", true)])
	p = Quality.People.new()
	p.recovering = true
	for i in Quality.People.FRAMES:
		p.measure(Vector2(8.0, 4.0))
	check(not p.admit("theirs", line) and p.trial == null, "no file starts being measured while the ladder gets over a spike")
	check(not p.admit("mine", line, Vector2.ZERO, true) and p.trial != null, "but the wearer's own, worn meanwhile, which may be what holds it")
	p = Quality.People.new()
	for i in Quality.People.FRAMES:
		p.measure(Vector2(8.0, 4.0))
	check(not p.admit("theirs", line) and p.trial.key == "theirs", "another player's file is being read")
	for i in Quality.People.FRAMES * 2:
		p.admit("mine", line, Vector2.ZERO, true)
		if p.trial != null and p.trial.own:
			break
		p.measure(Vector2(8.0, 4.0))
	check(p.trial != null and p.trial.own, "and gives way to the wearer's own, worn unpriced: %s" % p.why)
	p.admit("mine again", line, Vector2.ZERO, true)
	check(p.trial.key == "mine", "which gives way to none")
	a.free()
	q.free()


func _priming_ends_with_no_gpu_time_read() -> void:
	var q := Quality.new(func() -> float: return 72.0, null, Flora.new(Terrain.new(), Ground.new()))
	q.view = SubViewport.new()
	var primed := [0]
	q.rungs_primed.connect(func() -> void: primed[0] += 1)
	q._unfoveated_frames = Quality.FRESH_SWAPCHAIN_FRAMES
	q.frame(0.0, DT, 0.0, false)
	check(q._unfoveated_frames == Quality.FRESH_SWAPCHAIN_FRAMES, "a view not drawn counts no unfoveated frame")
	q.frame(0.0, DT)
	check(q._unfoveated_frames == Quality.FRESH_SWAPCHAIN_FRAMES - 1, "a drawn one does with no GPU time read")
	q._unfoveated_frames = 0
	var frames := q._priming.size() * Quality.PRIME_FRAMES
	for i in frames:
		q.frame(0.0, DT, 0.0, false)
	check(q.priming(), "a view not drawn primes nothing")
	for i in frames:
		q.frame(0.0, DT)
	check(not q.priming() and primed[0] == 1, "drawn frames prime every rung with no GPU time read")
	q._flora.free()
	q.view.free()
	q.free()


func _the_ladder_is_not_stepped_by_a_file_tried_in_the_scene() -> void:
	var q := Quality.new(func() -> float: return 72.0, null, Flora.new(Terrain.new(), Ground.new()))
	q.view = SubViewport.new()
	q._warm = Quality.WARMUP_S + 1.0
	q._primed = q._priming.size() * Quality.PRIME_FRAMES
	var way := Avatar.Way.new("file", Avatar.Worn.new(), false)
	for i in Quality.People.FRAMES:
		q.people.measure(Vector2(8.0, 0.0))
	q.governor._average = 8.0
	q.governor.level = 0
	q.admit(way)
	check(q.people.gives == 0.0, "no step is offered for a figure out of view")
	var figure := Avatar.new()
	q._watched = figure
	q.people.trial.rung = 2
	q.people.trial.shown = true
	q.people.trial.limit = Vector2(100.0, 100.0)
	q._watched_under = [q.step(), q.map.on]
	var whole := [true]
	q.standing = func() -> bool: return whole[0]
	var drawn := [false]
	q.all_drawn = func() -> bool: return drawn[0]
	for i in 6:
		q.frame(q.budget_ms * 1.3 + 0.001 * (i % 2), DT)
	check(q.governor.level == 0 and q.people.trial != null and q.people.trial.frames.is_empty(), "nor do those whose pipelines still compile, which are no reading, not to %d" % q.governor.level)
	drawn[0] = true
	for i in 6:
		q.frame(q.budget_ms * 1.3 + 0.001 * (i % 2), DT)
	check(q.governor.level == 0 and q.people.trial != null, "frames of a file tried in view take no step, not to %d" % q.governor.level)
	whole[0] = false
	for i in 6:
		q.frame(q.budget_ms * 1.3 + 0.001 * (i % 2), DT)
	check(q.governor.level > 0, "those it is out of view in do")
	q.governor = Quality.Governor.new(Quality.rungs().size() - 1)
	whole[0] = true
	drawn[0] = false
	_try_anew(q, figure)
	for i in Quality.People.FRAMES:
		q.frame(q.budget_ms * 1.3 + 0.001 * (i % 2), DT)
	check(q.governor.level == 0 and q.people.trial != null, "a figure compiling keeps its step for %d frames, not to %d" % [Quality.People.FRAMES, q.governor.level])
	for i in 6:
		q.frame(q.budget_ms * 1.3 + 0.001 * (i % 2), DT)
	check(q.governor.level > 0, "and those still compiling after %d" % Quality.People.FRAMES)
	_try_anew(q, figure)
	q._undrawn = Quality.People.FRAMES + 1
	q.governor = Quality.Governor.new(Quality.rungs().size() - 1)
	q._watched_under = [q.step(), q.map.on]
	drawn[0] = true
	for i in 6:
		q.frame(q.budget_ms * 1.3 + 0.001 * (i % 2), DT)
	check(q.governor.level == 0 and q.people.trial != null, "once drawn whole it is read at its step however long it compiled, not at %d" % q.governor.level)
	whole[0] = false
	_a_file_not_yet_whole_in_view_is_climbed_under_by_none(q, figure)
	figure.free()
	q._flora.free()
	q.view.free()
	q.free()


func _try_anew(q: Quality, figure: Avatar) -> void:
	q.people.trial = Quality.People.Trial.new("file", Vector2(100.0, 100.0))
	q.people.trial.rung = q.people.trial.rungs.size()
	q.people.trial.shown = true
	q.people.trial.limit = Vector2(100.0, 100.0)
	figure.way = Avatar.Way.new("file", Avatar.Worn.new(), false)
	q._watched = null
	q.watch(figure)


func _a_file_not_yet_whole_in_view_is_climbed_under_by_none(q: Quality, figure: Avatar) -> void:
	var now := [q._tick]
	q.clock = func() -> int: return now[0]
	var calm := func(frames: int) -> int:
		for i in frames:
			now[0] += roundi(DT * 1e6)
			q.frame(q.budget_ms * 0.3 + 0.001 * (i % 2), DT)
		return q.governor.level
	q.governor = Quality.Governor.new(Quality.rungs().size() - 1, PackedInt32Array(), 5)
	_try_anew(q, figure)
	check(calm.call(Quality.People.PATIENCE - 1) == 5 and q.people.trial != null, "a file let in and not yet whole in view keeps its step and its try, not step %d" % q.governor.level)
	q.people.trial = null
	q._watched = null
	check(calm.call(72 * 10) < 5, "without one the same calm is climbed after")


func _the_headroom_leaves_out_what_is_drawn_off_the_view() -> void:
	var q := Quality.new(func() -> float: return 72.0, null, Flora.new(Terrain.new(), Ground.new()))
	q.view = SubViewport.new()
	q._warm = Quality.WARMUP_S + 1.0
	q._primed = q._priming.size() * Quality.PRIME_FRAMES
	q._off_avatar = Avatar.new()
	q._off_avatar.core_ms = 3.0
	q.people.trial = Quality.People.Trial.new("file", Vector2.ONE, Vector2.ZERO)
	q.people.trial.rung = 2
	q.frame(8.0, DT, 5.0)
	check(q.people._ms[0] == Vector2(8.0, 2.0), "the main thread's time is the frame's less the figure's posed off the view: %s" % q.people._ms)
	q._off_avatar.visible = false
	q.frame(9.0, DT, 5.0)
	check(q.people._ms[1] == Vector2(9.0, 5.0), "hidden, the figure is not posed, so nothing is left out: %s" % q.people._ms)
	q._off_avatar.free()
	q._flora.free()
	q.view.free()
	q.free()


## Files by key, each measured in the scene to fit at its cost.
func _priced(costs: Dictionary) -> Dictionary:
	var out := {}
	for key: String in costs:
		out[key] = Quality.People.File.new()
		out[key].reads(costs[key], 1.0, 0, Quality.People.Read.SCENE)
		out[key].fitted = true
	return out


## One read off the view and refused at `ms`.
func _refused(ms: Vector2) -> Quality.People.File:
	var f := Quality.People.File.new()
	f.reads(ms, 1.0, 0, Quality.People.Read.OFF_VIEW)
	f.held = true
	return f


## Lets the unmeasured file `key` in to be measured in view, its frames off the view taking `ms` at every rung.
func _let_in(p: Quality.People, key: String, line: float, ms := 0.1) -> bool:
	if p.admit(key, line) or p.trial == null or p.trial.key != key or not p.trial.off_view():
		return false
	for r in 2:
		_off(p, ms, Quality.Map.TRIAL_FRAMES)
	_clean(p)
	return p.admit(key, line)


## A window of frames as they ran before the file was drawn off the view.
func _clean(p: Quality.People) -> void:
	var ms := Quality.People.median(p._ms)
	for i in Quality.People.FRAMES:
		p.measure(ms)


## Frames of `ms` off the view, all drawn: the GPU timer's settle, then `frames` more.
func _off(p: Quality.People, ms: float, frames: int) -> void:
	for i in Quality.Map.SETTLE_FRAMES + frames:
		if p.trial != null:
			p.probe(Vector2(ms, 0.0), true)


## Frames of `ms` with the file being measured in view: the GPU timer's settle, then `frames` more.
func _try(p: Quality.People, ms: float, frames: int) -> void:
	for i in Quality.Map.SETTLE_FRAMES + frames:
		p.measure(Vector2(ms, 0.0), true)


func _a_pinned_step_holds_the_density_map() -> void:
	var terrain := Terrain.new()
	var flora := Flora.new(terrain, Ground.new())
	root.add_child(flora)
	var foveated := -1
	for i in Quality.ladder.size():
		if Quality.ladder[i].foveation > 0:
			foveated = i
			break
	for pinned: bool in [true, false]:
		var q := Quality.new(func() -> float: return 72.0, null, flora)
		root.add_child(q)
		q.view = SubViewport.new()
		q._foveates = true
		var now := [0]
		q.clock = func() -> int: return now[0]
		if pinned:
			q.pin = foveated
		for i in int((Quality.WARMUP_S + 5.0) * 72):
			now[0] += int(1e6 / 72.0)
			if not pinned:
				q.governor.level = foveated
			q.frame((BUDGET * 5.0 if q.map.on else BUDGET * 0.5) + 0.001 * (i % 2), DT)
		check(q.map.on == pinned, "a density map making the frame five times the period %s: on %s" % ["stays on under a pin" if pinned else "comes off a governed step", q.map.on])
		if not pinned:
			q.pin = foveated
			check(q.map.on, "a pin taken with the map off puts it back on")
		q.view.free()
		q.free()
	flora.free()
