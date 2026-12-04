# Content rating questionnaire: draft answers

Answer for the build you ship. These answers follow what the code of version 1.0.0 does; the owner must play the build and confirm each line before submitting,
because the stores check and can remove an app that under-answers. Background: `docs/RELEASE.md` section 7.

## Facts about the build
- Third-person shooting, frequent. Enemies are alien creatures, machines and armed human operatives of the Authority.
- Bystanders walk the streets. OPTIONS, PLAY, CIVILIAN HARM decides if they can be hurt; it is a player option, so answer as if it is on.
- Blood and gore: `Game.graphic_violence` is off and no option turns it on. Hits on people show dust and armour chips; aliens dissolve into light.
- No sexual content, no nudity, no gambling, no drugs, alcohol or tobacco use by the player.
- No chat, no user-generated content, no location sharing, no purchases, no adverts, no internet use.
- Story text: read `godot/scripts/story/` once for language before answering the profanity question.

## IARC (Google Play, and the other stores that use it)
| Question | Draft answer |
|---|---|
| Category | Game |
| Violence | Yes |
| Violence towards human-like characters | Yes (armed human enemies; bystanders with CIVILIAN HARM on) |
| Is the violence realistic, or fantasy / science fiction? | Fantasy / science fiction setting, human-like targets |
| Blood or gore | No |
| Can the player harm defenceless or innocent characters? | Yes (bystanders, while CIVILIAN HARM is on) |
| Is that rewarded? | No |
| Fear / horror | Mild (alien swarms) |
| Sexual content or nudity | No |
| Language | Confirm after reading the story text; expected none or mild |
| Controlled substances | No |
| Gambling, simulated gambling | No |
| Crude humour | No |
| Users can interact or exchange content | No |
| Shares the user's location | No |
| Digital purchases | No |
| Unrestricted internet access | No |

Expected result: around ESRB Teen or Mature 17+, PEGI 16, USK 16. The project's own target is mature (17+). Take the result the questionnaire gives; do not aim for a lower one.

## Apple age rating
| Item | Draft answer |
|---|---|
| Cartoon or fantasy violence | Frequent / intense |
| Realistic violence | Infrequent / mild (human enemies, no blood) |
| Prolonged graphic or sadistic realistic violence | None |
| Profanity or crude humour | Confirm after reading the story text |
| Mature / suggestive themes | Infrequent / mild |
| Horror / fear themes | Infrequent / mild |
| Medical / treatment information, alcohol, tobacco, drugs | None |
| Simulated gambling, contests | None |
| Sexual content or nudity | None |
| Unrestricted web access, user-generated content, messaging | No |

Expected result: 12+ or 17+ depending on the violence answers.
