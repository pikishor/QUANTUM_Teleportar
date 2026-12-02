# audit:missions (done)

agent id ac1886990547b6a08, 225 events, first activity 2026-12-02T07:23:04.119Z, last activity 2026-12-02T07:32:02.110Z

## Final report

{"findings": [{"title": "CONTINUE after quitting in the middle of any board or story mission drops the player into a retired old-campaign chapter", "severity": "broken", "where": "godot/scripts/missions/campaign_runner.gd:323-337, 948-960 (start_custom / _set_checkpoint); godot/scripts/progress/progress.gd:649-663, 1166-1179 (_begin_chapter_run / continue_game)", "evidence": "Board and story missions run through CampaignRunner.start_custom(), which borrows the current story chapter index (0 in the live game) and writes its checkpoint to the save as {chapter: 0, step: N}. On CONTINUE, continue_game() sees checkpoint.chapter == sector and calls campaign.resume(cp); by then the borrowed entry is gone, so resume() starts the OLD CampaignData chapter 0 at the board mission's step index. Confirmed with a headless probe on the real main scene (new game, accept a board mission, pause to save, CONTINUE): board state idle, campaign active, chapter title 'THE SPLIT HOUR', line '1/3 CROSS THE TRADING FLOOR TO THE BEACON', clears_sector true, while the board's STORY card still says LANDFALL. Because the first mission auto-starts 3.5 s after PLAY, a new player who closes the app during the first mission hits this on the next launch. Finishing that stray chapter then triggers the old SECTOR win screen.", "fix_idea": "Do not write a Progress checkpoint for start_custom runs (or tag it custom and ignore it on load); on CONTINUE in board mode always free-roam and let StoryRunner.story_cp / the board resume the mission. Add a test: accept offer, save, continue, assert campaign is idle or running the same board chapter."}, {"title": "Story chapter / sector never advances in the live game, so everything gated on it stays locked forever", "severity": "broken", "where": "godot/scripts/story/story.gd:475-516; godot/scripts/progress/progress.gd:550-554; godot/scripts/story/story_missions.gd:244; godot/scripts/progress/economy.gd:39-52; godot/scripts/progress/safehouses.gd:60-75", "evidence": "Game.story.chapter only changes on next_sector (after Game.win) or set_chapter(sector). In the live game every mission (board offers mission_board.gd:284 ff., the twelve story missions story_missions.gd:244) has clears_sector false, so Game.win() is never called and Progress.sector / unlocked stay 0 / 1. Probe after a finished mission: story.chapter=0 sector=0 unlocked=1. Consequences in code: heists need chapter 2/4/6 (HEIST_CHAPTER), side jobs chapter 1-4 (SIDE_CHAPTER), stealth jobs 1-3, safehouses DEPOT/PENTHOUSE/BUNKER need sector 2/4/6 (SAFEHOUSE_CHAPTER, chapter_ok uses prog.unlocked), enemy mix (enemy_manager.gd:567 pick_type by chapter: snipers and brutes from chapters 3-4), reward scaling by sector (mission_rewards.gd:218, Progress.difficulty(chapter)), the CHAPTERS select (needs unlocked >= 2). bosses_cleared can only ever hold chapter 0 (campaign_runner.gd:1790-1797), so the PENTHOUSE goal 'DEFEAT 3 OVERSEERS' and the BUNKER goal 'FINISH 3 HEISTS' cannot be met.", "fi...

## Last notes of the agent

- (none)

## Recent steps (last 40)

- 07:25:52 Find what depends on story chapter index
- 07:25:55 Check chapter derivations and unlock gates
- 07:25:57 Check where story chapter advances and gates values
- 07:26:02 Verify sector advancement paths in the live flow
- 07:26:05 Read safehouse gating
- 07:26:09 Read progress purchase functions
- 07:26:13 Check app-pause saves and hero mode effects on unlocks
- 07:26:17 Read reward grant and ladder target
- 07:26:23 Read reward hook and result card head
- 07:26:27 Check order of hook vs board campaign connections
- 07:26:32 Read weapon ladder chapter rewards and route text
- 07:26:43 Read pause menu layout and menu flags
- 07:26:47 Check level-up messaging vs cut skill screen
- 07:26:51 Confirm skill point toast conditions
- 07:26:53 Read HUD objective line logic
- 07:26:56 Check how SKIP STEP works on touch
- 07:27:07 Skim freedom crates and jobs
- 07:27:11 List all user save files and jobs persistence
- 07:27:16 Check reset and demo isolation of side save files
- 07:27:20 Check which side saves reset on new game or leak from demo
- 07:27:23 Check alien world and outskirts reset paths
- 07:27:27 Verify alien site state reset on every new_game
- 07:27:35 Check demo leakage in world roam and jobs
- 07:28:00 Run second short headless probe for rewards, hero mode, waypoint and alien site persistence
- 07:28:44 Check map discovery outside the city grid
- 07:28:52 Skim economy and upgrade constants
- 07:28:56 Read player respawn
- 07:28:58 Find respawn handlers
- 07:29:02 Read player reset on respawn
- 07:29:08 Check respawn location logic
- 07:29:13 Check retry handling for world, air, and tank mission steps
- 07:29:26 Check boss and safehouse earn-goal reachability
- 07:29:31 Check free-roam pointers to missions
- 07:29:42 Read shop screen structure
- 07:29:56 Check whether street jobs auto-start during missions
- 07:29:58 Read job auto-start logic
- 07:30:00 Check job tick gating against running missions
- 07:30:07 Read job start remainder and cancel logic
- 07:30:18 Read mission guide stuck handling
- 07:32:02 

## Files this agent edited or wrote (last 80, via Edit/Write; shell edits are not listed: use git status)

- (none)
