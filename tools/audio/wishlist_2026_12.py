"""Wunschliste Klänge für ElevenLabs (Christian 19.12.2026: „viel mehr Geräusche … immer etwas Neues hören“).
Eine Quelle für die Tabelle, die Christian abarbeitet, und für die spätere Zuordnung in sfx.py.
Aufruf: python3 wishlist_2026_12.py AUSGABE.xlsx   (schreibt auch wishlist_2026_12.json daneben)
Felder: Bereich, id, Schleife, Sekunden, Varianten, Prio (1 = zuerst), Prompt (englisch, höchstens 450 Zeichen), Zweck.
start = erste Nummer (wenn es von der id schon Aufnahmen gibt)."""
import json, os, sys

S = []
def a(bereich, id, loop, sec, var, prio, prompt, zweck, start=1):
    assert len(prompt) <= 450, (id, len(prompt))
    S.append(dict(bereich=bereich, id=id, loop=loop, sec=sec, var=var, prio=prio, prompt=prompt, zweck=zweck, start=start))

M = "Manipulator"
a(M, "manipulator_presence", True, 20, 1, 1, "Very quiet eerie room tone: low electrical transformer hum with faint irregular dry ticking and a barely audible insect-wing flutter, tense, close, no music, no voices, seamless loop", "Grundton, solange er im Haus ist (leise, wird mit der Nähe lauter)")
a(M, "manipulator_click", False, 1, 5, 1, "Single dry bony click-clack, like a knuckle joint cracking right next to the microphone, very close, dry, no reverb, no music", "Sein Erkennungslaut, wenn er die Stelle wechselt")
a(M, "manipulator_shift", False, 1.5, 4, 1, "Quick soft whoosh of displaced air followed by a muffled thump on a wooden floor, something changing position in a room in an instant, dry, close, no music", "Ungesehener Ortswechsel")
a(M, "manipulator_touch", False, 3, 4, 2, "Slow deliberate fingertips dragging across a rough wooden table surface, quiet, intimate, close microphone, no music", "Er fasst Dinge an")
a(M, "manipulator_object", False, 2, 5, 2, "A small household object being lifted carefully and set down again on a wooden shelf, soft clink, quiet room, close, no music", "Er stellt einen Gegenstand um")
a(M, "manipulator_exhale", False, 3, 4, 2, "Long slow dry exhale through a hollow tube, inhuman, papery, slightly rattling at the end, very close, no music", "Atem, wenn man ihm nahe kommt")
a(M, "manipulator_wire", False, 2, 4, 2, "Short electrical crackle and buzzing sizzle as an old light bulb is disturbed and flickers, close, dry, no music", "Er spielt an Lampen und Schaltern")
a(M, "manipulator_caught", False, 2, 4, 1, "Startled wet hiss followed by rapid light skittering of many small limbs across a wooden floor, fleeing, close then fading, no music", "Ertappt: er huscht weg")
a(M, "manipulator_ceiling", False, 3, 3, 3, "Slow soft creeping across a wooden ceiling from above, light tapping of thin limbs, dust trickling, quiet room, no music", "Er sitzt über einem")

H = "Huscher"   # Christian 19.12.: neuer Gegner, flink auf allen Vieren, sucht nachts eine Lücke ins Haus
a(H, "scurrier_run_snow", False, 3, 5, 1, "Very fast light four-legged scurrying across crusty snow, rapid pattering of small clawed limbs, a short burst passing from left to right then stopping abruptly, quiet night, no music", "Er rennt ums Haus (Schub, dann Stille)")
a(H, "scurrier_run_wood", False, 2.5, 5, 1, "Very fast light scurrying of a four-legged creature across a wooden porch, rapid dry claw pattering on planks, short burst that stops abruptly, close, no music", "Er rennt über die Gred und durchs Haus")
a(H, "scurrier_run_roof", False, 3, 4, 1, "Rapid light scurrying across a wooden shingle roof heard from inside the house, quick claw pattering crossing overhead from one side to the other, muffled, no music", "Er rennt übers Dach")
a(H, "scurrier_door_try", False, 2.5, 5, 1, "Frantic quick rattling of an old iron door latch and fast scratching at the bottom edge of a wooden door, impatient, stops suddenly, close, no music", "Er rüttelt an der Tür")
a(H, "scurrier_window_try", False, 2, 5, 1, "Quick frantic claw scratching and tapping on a window frame and glass pane from outside, fast and nervous, stops suddenly, close, no music", "Er probiert ein Fenster")
a(H, "scurrier_chitter", False, 1.5, 6, 1, "Short rapid dry chittering clicks of an unknown small predator, like fast teeth chatter mixed with a wet throat click, nervous, close, dry, no music", "Sein Laut, wenn er stillsitzt und horcht")
a(H, "scurrier_sniff_gap", False, 2, 4, 2, "Fast shallow sniffing at a gap under a door, many quick short inhales, eager, very close, no music", "Er wittert an Ritzen")
a(H, "scurrier_chimney", False, 5, 3, 2, "Something scrambling down inside a brick chimney, claws scraping on stone, soot and grit trickling down, ending with a soft thump, heard from inside the room, no music", "Er kommt durch den kalten Kamin")
a(H, "scurrier_rummage", False, 3, 4, 2, "Small fast creature knocking things over inside a wooden cabin, a tin cup falls, quick skittering, a chair leg scrapes, hectic, close, no music", "Er wühlt im Haus")
a(H, "scurrier_attack", False, 1.5, 5, 1, "Sudden sharp inhuman screech with a fast lunge and a wet snapping bite, very short and violent, close, dry, no music", "Er springt einen an")
a(H, "scurrier_hurt", False, 1.2, 4, 2, "Short high-pitched pained yelp of an inhuman creature followed by rapid scrambling away, close, no music", "Getroffen: er lässt ab")
a(H, "scurrier_dart", False, 1, 5, 2, "A single very fast whoosh of something small sprinting past through undergrowth, twigs snapping, gone in a second, daytime forest, no music", "Am Tag: huscht zwischen den Bäumen durch")

K = "Kreatur"
a(K, "creature_sniff", False, 2, 4, 1, "Wet deliberate sniffing of a large unknown animal scenting the air, three short inhales, close, dry, no music", "Sie wittert an Tür und Fenster")
a(K, "creature_gurgle", False, 3, 4, 2, "Low wet throat gurgle of an inhuman creature at rest, clicking in the throat, slow, close, no music", "Ruhelaut, wenn sie wartet")
a(K, "creature_whisper", False, 5, 5, 1, "Layered unintelligible whispering of several inhuman voices, like reversed speech, breathy and dry, surrounding the listener, no real words, no music", "Wenn sie einem ins Hirn dringt")
a(K, "creature_window_tap", False, 2.5, 5, 1, "Long fingernails tapping slowly and irregularly on a glass window pane from outside, four taps, quiet night, close, no music", "Sie klopft an die Scheibe")
a(K, "creature_wall_drag", False, 4, 4, 1, "Claws dragging slowly along the outside of a wooden log wall, long scrape moving from left to right, quiet night, no music", "Sie streicht ums Haus")
a(K, "creature_far_call", False, 6, 4, 1, "Distant long hollow inhuman call echoing across a snowy forest valley at night, rising then falling, lonely, natural reverb, no music", "Ruf aus der Ferne, bevor sie kommt")
a(K, "creature_roof_crawl", False, 4, 3, 2, "Something heavy crawling slowly over a wooden shingle roof, claws scraping, wood creaking under weight, heard from inside the house, muffled, no music", "Sie ist auf dem Dach")
a(K, "creature_door_lean", False, 3, 4, 2, "A heavy body leaning slowly against a wooden door, the door frame creaking under pressure, soft breathing behind it, close, no music", "Sie drückt gegen die Tür")
a(K, "creature_mimic_knock", False, 3, 3, 3, "Three polite soft knocks on a wooden door, a pause, then one much slower knock, quiet house at night, close, no music", "Sie klopft wie ein Mensch")

Z = "Zerfleischer"
a(Z, "mauler_growl_idle", True, 15, 1, 1, "Deep continuous chest growl of a very large predator, rumbling, breathing in and out, menacing but calm, close, no music, seamless loop", "Knurren, solange er lauert")
a(Z, "mauler_breath", False, 3, 4, 1, "Heavy wet panting of a huge beast after running, hot breath, slightly rattling, close, no music", "Hecheln nach der Jagd")
a(Z, "mauler_sniff", False, 2, 4, 2, "Powerful snorting sniffs of a large predator following a scent trail on snow, close, no music", "Er nimmt die Fährte auf")
a(Z, "mauler_howl_far", False, 7, 4, 1, "Distant deep inhuman howl across a mountain forest, lower than a wolf, ending in a broken growl, natural echo, cold night, no music", "Heulen aus der Ferne")
a(Z, "mauler_eat", True, 12, 1, 2, "Large predator tearing and chewing meat, wet ripping, bones cracking, low growls between bites, close, no music, seamless loop", "Er frisst am Kadaver")
a(Z, "mauler_pain", False, 2, 4, 2, "Sharp pained yelp and snarl of a huge beast recoiling from bright light, short, close, no music", "Vom Licht getroffen")
a(Z, "mauler_claw_wood", False, 3, 4, 2, "Huge claws raking violently down a wooden door, splinters, three heavy strokes, close, no music", "Er kratzt an Tür und Wand")
a(Z, "mauler_charge", False, 3, 3, 1, "Heavy four-legged beast charging through deep snow and underbrush, fast pounding steps getting closer, branches snapping, no music", "Ansturm")
a(Z, "mauler_brush", False, 3, 4, 3, "Something very large pushing slowly through dense frozen bushes, branches bending and snapping back, no footsteps, no music", "Er schiebt sich durchs Gebüsch")

SU = "Sucher"
a(SU, "seeker_scan", False, 3, 4, 1, "Organic sonar-like chirp rising in pitch, wet and clicking, like a bat mixed with a dolphin and an insect, eerie, close, no music", "Er tastet die Umgebung ab")
a(SU, "seeker_arm_reach", False, 2.5, 4, 1, "Wet stretching of sinew and cartilage, a long limb extending slowly, sticky and creaking, close, no music", "Der Arm streckt sich")
a(SU, "seeker_wall_pass", False, 3, 4, 1, "Something soft and wet pushing through a wooden wall, wood fibres creaking and parting, slimy squelch, close, no music", "Der Arm kommt durch die Wand")
a(SU, "seeker_lost", False, 3, 3, 2, "Descending disappointed chittering of an insect-like creature, slowing down and fading, close, no music", "Er hat einen verloren")
a(SU, "seeker_found", False, 2, 3, 1, "Sharp excited rising trill of an insect-like creature, fast clicking that accelerates, close, no music", "Er hat einen gefunden")
a(SU, "seeker_idle_tick", True, 12, 1, 2, "Slow irregular ticking and soft clicking of a large insect-like creature standing still, like cooling metal and chitin, quiet, no music, seamless loop", "Ruhelaut im Stand")

W = "Wechselbalg"
a(W, "changeling_settle", False, 2, 5, 2, "Old wooden furniture settling with a soft creak and one tiny wet sticky sound at the end, quiet room, close, no music", "Die Tarnung rückt sich zurecht")
a(W, "changeling_blink", False, 1, 4, 3, "Very quiet moist click, like a wet eyelid closing and opening, extremely close, dry, no music", "Es beobachtet")
a(W, "changeling_follow", False, 3, 3, 2, "A wooden chair being moved very slowly a few centimetres across a wooden floor, short hesitant scrape, then silence, no music", "Es rückt nach, wenn man wegsieht")

SB = "Schellenbalg"
a(SB, "perchta_breath", False, 3, 4, 2, "Heavy slow breathing behind a carved wooden mask, hollow and muffled, slightly growling, close, no music", "Atem hinter der Maske")
a(SB, "perchta_fur", False, 2, 4, 3, "Heavy shaggy fur and leather straps rustling as a large figure shifts its weight, faint metal clink, close, no music", "Fell und Riemen")
a(SB, "perchta_bell_single", False, 1.5, 6, 1, "One single dull heavy iron cowbell clank, rough and low, then ringing out in cold night air, no music", "Einzelner Schellenschlag aus dem Wald")
a(SB, "perchta_chain", False, 3, 3, 3, "A short iron chain being dragged slowly over frozen ground and stones, cold night, no music", "Kette schleift")

D = "Drohne"
a(D, "drone_pass", False, 6, 3, 2, "Unknown hovering machine flying past overhead, deep pulsing hum with doppler shift, approaching and leaving, night sky, no music", "Überflug")
a(D, "drone_lock", False, 1.5, 3, 1, "Three fast cold electronic targeting tones rising in pitch, alien and precise, close, no music", "Sie hat einen erfasst")
a(D, "drone_ping", False, 1, 5, 2, "Single soft alien sonar ping with a watery tail, searching, no music", "Suchton")
a(D, "drone_power_down", False, 3, 2, 3, "Unknown machine powering down, pulsing hum falling in pitch and dying away, no music", "Sie gibt auf")

O = "Organismus"
a(O, "organism_breath", True, 15, 1, 1, "Slow wet breathing of an enormous fleshy mass, deep and cavernous, inhale and exhale every few seconds, faint dripping, no music, seamless loop", "Der große Knoten atmet")
a(O, "organism_squelch", False, 2, 5, 1, "Short wet squelch of soft flesh being pressed and released, sticky, close, no music", "Tritt auf eine Wucherung")
a(O, "organism_crackle", False, 3, 5, 2, "Slow organic crackling and creaking like roots growing through frozen soil and thin ice breaking, quiet, close, no music", "Es wächst")
a(O, "organism_cut", False, 1.5, 5, 1, "Axe blade chopping into wet fibrous flesh, thick squelching impact with a small spray, close, no music", "Wucherung weghacken")
a(O, "organism_burst", False, 2, 3, 2, "A fleshy pod bursting open with a wet pop and a hiss of escaping gas, close, no music", "Ausbruch")
a(O, "organism_underground", True, 20, 1, 2, "Very deep slow pulsing rumble from far below the ground, felt more than heard, like a giant heartbeat under the earth, no music, seamless loop", "Tief unter dem Wald, in Höhle und Schacht")

SA = "Sammler"
a(SA, "collector_step", False, 2, 6, 1, "One single very slow heavy but soft footstep of a five metre tall thin creature in deep snow, snow compressing under long toes, a faint dry wooden joint creak at the end, no music", "Sein Schritt")
a(SA, "collector_far", False, 6, 3, 1, "Far away in a silent snowy forest something very tall brushes through tree crowns, a trunk groans slowly, snow slides off branches, then silence, distant, no music", "Er ist irgendwo im Wald (auch als blinder Alarm)")
a(SA, "collector_bend", False, 3, 5, 1, "Dry wood fibres and old cartilage creaking slowly as something very tall bends down, long and careful, close, no voice, no music", "Er beugt sich zum Horchen herunter")
a(SA, "collector_found", False, 3, 3, 1, "A deep hollow intake of air through a large wooden tube, slow, resonant, ending abruptly in silence, unsettling, no voice, no music", "Er hat einen bemerkt")
a(SA, "collector_take", False, 8, 2, 1, "All sound slowly drains away until only a low hollow resonance like wind in a hollow tree remains, very calm, almost comforting, no melody, no music", "Er nimmt einen mit")

T = "Begegnungen am Tag"
a(T, "figure_run_far", False, 4, 4, 1, "Something large running fast through snow and frozen underbrush about fifty metres away, crossing from left to right, then silence, forest ambience, no music", "Etwas kreuzt weit vorn den Weg")
a(T, "figure_stop", False, 2, 3, 2, "Running footsteps in snow stopping abruptly, one last crunch, then complete silence, distant, no music", "Es bleibt stehen und sieht herüber")
a(T, "carcass_flies", True, 10, 1, 2, "A dense cloud of flies buzzing over a carcass, close, steady, no music, seamless loop", "Am frischen Kadaver")
a(T, "deer_panic", False, 4, 4, 1, "Several deer fleeing in panic through a snowy forest, hooves pounding, branches breaking, passing close by, no music", "Rehe rennen einem entgegen")
a(T, "treetop_shift", False, 3, 3, 2, "A heavy weight shifting high up in a spruce tree, branches creaking, a little snow and bark falling down, quiet forest, no music", "Etwas hängt oben im Baum")

WT = "Wald am Tag"
a(WT, "forest_winter_day", True, 30, 2, 1, "Very quiet snowy mountain spruce forest by day, soft air movement, a distant single bird now and then, snow muffling everything, wide stereo, no music, seamless loop", "Grundkulisse am Tag (leise!)")
a(WT, "wind_spruce_crowns", True, 30, 2, 1, "Wind moving through the crowns of tall spruce trees, slow swells, soft hissing of needles, no birds, no music, seamless loop", "Wind hoch in den Kronen")
a(WT, "wind_whistle_gap", True, 20, 1, 2, "Thin wind whistling through a narrow gap between rocks, rising and falling, cold, lonely, no music, seamless loop", "Wind an Fels und Hohlweg")
a(WT, "tree_creak", False, 3, 6, 1, "A tall frozen tree trunk creaking slowly as it sways, long woody groan, quiet winter forest, no music", "Stämme ächzen")
a(WT, "branch_fall", False, 2, 4, 2, "A dead branch breaking off high up and falling through other branches into snow, quiet forest, no music", "Ast bricht ab")
a(WT, "snow_slide", False, 2, 5, 1, "A load of snow sliding off a spruce branch and landing with a soft whump, the branch swinging back, quiet forest, no music", "Schnee rutscht vom Ast")
a(WT, "frost_crack", False, 1.5, 4, 2, "A single sharp crack of frost splitting inside a tree trunk, like a small rifle shot echoing in a cold forest, no music", "Frostriss im Stamm")
a(WT, "jay_call", False, 2, 4, 2, "A Eurasian jay giving its harsh rasping alarm screech twice, winter forest, medium distance, no music", "Eichelhäher warnt")
a(WT, "raven_call", False, 3, 4, 1, "A common raven calling with deep hollow croaks, three calls, flying high over a mountain forest, no music", "Kolkrabe")
a(WT, "tit_winter", False, 2, 6, 2, "A small flock of coal tits giving thin high winter contact calls in spruce trees, sparse, close, no music", "Meisen im Geäst (zu den kleinen Vögeln)")
a(WT, "buzzard_cry", False, 2.5, 3, 2, "A common buzzard giving its long mewing cry while circling high above, open sky, no music", "Bussard")
a(WT, "boar_grunt", False, 3, 3, 3, "A wild boar grunting and rooting in frozen ground, a few snorts, medium distance, forest, no music", "Wildschwein im Unterholz")
a(WT, "mouse_scurry", False, 1.5, 4, 3, "A mouse scurrying quickly across crusted snow and dry leaves, tiny fast rustle, very close, no music", "Zu den Mäusen")
a(WT, "brook_ice", True, 20, 1, 2, "A small mountain brook running under thin ice, muffled gurgling, hollow glassy tinkling, close, no music, seamless loop", "Bach im Winter")
a(WT, "distant_chainsaw", False, 8, 2, 2, "A chainsaw working very far away in a mountain forest, barely audible, revving twice, then stopping, no music", "Fern arbeitet jemand – es wohnt niemand hier")
a(WT, "distant_plane", False, 12, 2, 3, "A passenger jet passing very high overhead, faint distant rumble fading in and out, open sky, no music", "Die Welt draußen gibt es noch")
a(WT, "distant_dog", False, 3, 3, 3, "A dog barking a few times very far away across a valley, faint, natural echo, no music", "Ferner Hund")
a(WT, "chop", False, 1, 5, 1, "A single axe blow splitting a dry log on a chopping block, sharp woody crack, outdoors, cold air, no music", "Holzhacken – mehr Varianten (für eigenes Hacken und den Ton aus der Ferne)", 2)

WN = "Wald bei Nacht"
a(WN, "forest_winter_night", True, 30, 2, 1, "Almost silent snowy forest at night, very faint air movement, occasional tiny tick of frost, deep stillness, wide stereo, no animals, no music, seamless loop", "Grundkulisse nachts")
a(WN, "fox_scream", False, 3, 4, 1, "A red fox screaming at night, harsh hoarse scream repeated twice, sounds almost like a woman screaming, distant, snowy forest, no music", "Fuchsschrei – klingt wie ein Mensch")
a(WN, "wolf_far", False, 7, 3, 2, "A single wolf howling very far away in a mountain forest at night, long and lonely, natural echo, no music", "Ferner Wolf")
a(WN, "unknown_call", False, 4, 6, 1, "An animal call that cannot be identified, somewhere between a bird, a deer and a human voice, single cry, distant, forest at night, unsettling, no music", "Ein Ruf, den man nicht zuordnen kann")
a(WN, "snow_steps_far", True, 10, 2, 1, "Slow heavy footsteps crunching in snow far away, pausing every few steps as if listening, quiet night forest, no music, seamless loop", "Schritte im Schnee, weit weg")
a(WN, "tree_knock", False, 3, 5, 1, "Three slow hard knocks of wood on a tree trunk, evenly spaced, echoing through a silent night forest, no music", "Klopfen an einen Stamm")
a(WN, "tree_knock_answer", False, 4, 3, 2, "Two wooden knocks on a tree trunk far away, answered after a pause by one closer knock from another direction, silent night forest, no music", "Klopfen – und Antwort")
a(WN, "ground_rumble", False, 6, 3, 1, "Deep subterranean rumble from far below, the ground humming, small stones trembling, slowly fading, no music", "Etwas bewegt sich unter dem Wald")
a(WN, "ice_lake_groan", False, 5, 3, 3, "Eerie groaning and pinging of thick ice on a frozen lake at night, long alien tones, distant, no music", "Eis singt")
a(WN, "wings_overhead", False, 2.5, 4, 2, "Large wings passing low overhead in the dark, heavy slow wingbeats, air rushing, no call, no music", "Etwas fliegt dicht über einen")

H = "Hütte"
a(H, "house_settle", False, 2, 8, 1, "An old log cabin settling in the cold, single dry timber pop or short creak, quiet room, close, no music", "Das Haus arbeitet (viele Varianten!)")
a(H, "stove_tick", False, 2, 5, 2, "Hot cast iron stove ticking and pinging as it heats up, a few metallic ticks, quiet room, close, no music", "Ofen knackt")
a(H, "stove_roar", True, 15, 1, 1, "Fire burning inside a closed tiled stove, muffled roar and soft crackle behind an iron door, cosy, close, no music, seamless loop", "Feuer im Kachelofen (hinter der Tür)")
a(H, "wind_chimney", True, 15, 1, 1, "Wind moaning down a chimney, hollow rising and falling tone, heard from inside a quiet cabin, no music, seamless loop", "Wind im Kamin")
a(H, "window_rattle", False, 2, 4, 2, "An old wooden window rattling in its frame as a gust of wind hits it, glass buzzing slightly, from inside, no music", "Fenster klappert")
a(H, "gust_on_cabin", False, 4, 4, 2, "A strong gust of wind hitting a log cabin, the whole building creaking, air whistling through small gaps, from inside, no music", "Bö trifft das Haus")
a(H, "attic_scurry", False, 3, 5, 1, "A mouse running across wooden floorboards in the attic above, quick light patter, heard through the ceiling, no music", "Maus auf dem Dachboden")
a(H, "attic_step", False, 2, 4, 1, "One single slow heavy footstep on old floorboards directly above, the ceiling creaking, then silence, no music", "Ein Schritt über einem")
a(H, "cellar_tone", True, 15, 1, 2, "Low damp cellar room tone, faint hum, a very slow drip somewhere, stone walls, oppressive, no music, seamless loop", "Kellerraum")
a(H, "fridge_hum", True, 12, 1, 3, "An old refrigerator humming, compressor buzz with a slight rattle, kitchen, close, no music, seamless loop", "Kühlschrank (nur mit Strom)")
a(H, "clock_tick", True, 10, 1, 2, "An old wooden wall clock ticking slowly, hollow tick-tock, quiet room, close, no music, seamless loop", "Wanduhr")
a(H, "pipe_knock", False, 2.5, 4, 2, "Old water pipes knocking inside a wall, three dull metallic knocks, getting quieter, no music", "Leitungen klopfen")
a(H, "door_handle_slow", False, 2.5, 4, 1, "An old door handle being pressed down very slowly from the other side, spring creaking, then released, close, no music", "Jemand drückt langsam die Klinke")
a(H, "chair_scrape", False, 1.5, 5, 1, "A wooden chair being pushed back a little on a wooden floor in the next room, short scrape, muffled through a wall, no music", "Stuhl rückt nebenan")
a(H, "wall_scratch_inside", False, 3, 5, 1, "Slow scratching from inside a wooden wall, something small and patient, moving a little to the side, close, no music", "Kratzen in der Wand")
a(H, "whisper_next_room", False, 5, 5, 1, "Two people whispering urgently in the next room, muffled through a wooden wall, no words can be understood, stops suddenly, no music", "Flüstern nebenan")
a(H, "breath_under_bed", False, 4, 3, 2, "Slow quiet breathing coming from under a bed, slightly wet, very close to the floor, silent room, no music", "Atem unter dem Bett")
a(H, "cup_clink", False, 1, 4, 3, "A ceramic cup being put down on a saucer in a quiet kitchen in the next room, single soft clink, no music", "Geschirr klirrt nebenan")
a(H, "curtain_move", False, 1.5, 3, 3, "Heavy fabric curtain sliding a short way along a wooden rod, soft rings rattling, quiet room, no music", "Vorhang bewegt sich")
a(H, "shed_door_bang", False, 2, 4, 2, "A loose wooden shed door banging shut in the wind, rattling latch, outdoors, medium distance, no music", "Schuppentür schlägt")
a(H, "roof_snow_slide", False, 3.5, 3, 2, "A large sheet of snow sliding off a cabin roof and thumping onto the ground outside, heard from inside, no music", "Schnee rutscht vom Dach")
a(H, "icicle_fall", False, 1.5, 4, 3, "An icicle breaking off the eaves and shattering on frozen ground, outdoors, close, no music", "Eiszapfen fällt")
a(H, "floor_under", False, 3, 4, 2, "Something moving under wooden floorboards, a slow drag and one dull bump from below, heard from inside the room, no music", "Etwas unter dem Boden")
a(H, "generator_stutter", False, 3, 3, 2, "A small petrol generator coughing, stuttering and almost dying, then catching again, outdoors, no music", "Aggregat stottert")

P = "Spieler"
a(P, "breath_cold", True, 10, 1, 1, "A man breathing calmly through his nose and mouth in cold air outdoors, slow, natural, very close, no music, seamless loop", "Eigener Atem draußen (ruhig)")
a(P, "breath_scared", True, 10, 1, 1, "A man breathing fast and shaky with fear, trying to stay quiet, small trembling inhales, very close, no music, seamless loop", "Atem bei Angst")
a(P, "breath_run", True, 8, 1, 2, "A man panting hard after running, out of breath, cold air, very close, no music, seamless loop", "Atem nach dem Rennen")
a(P, "breath_hold", False, 4, 3, 2, "A man taking a sharp breath, holding it in complete silence, then letting it out slowly and shakily, very close, no music", "Atem anhalten im Versteck")
a(P, "gasp", False, 1, 5, 1, "A man's sharp startled gasp, short intake of breath, very close, dry, no music", "Schreck")
a(P, "shiver", False, 2.5, 3, 2, "A man shivering with cold, teeth chattering, shaky breath, very close, no music", "Frieren")
a(P, "cloth_rustle", False, 1, 8, 1, "A thick winter jacket rustling as someone turns quickly, nylon and padding, very close, dry, no music", "Kleidung bei jeder schnellen Bewegung")
a(P, "swallow", False, 1, 3, 3, "A nervous dry swallow, very close, quiet, no music", "Schlucken in der Stille")
a(P, "axe_whoosh", False, 0.7, 5, 2, "A heavy axe swung fast through the air, short low whoosh, close, dry, no music", "Axt in der Luft")
a(P, "watch_beep", False, 0.5, 3, 3, "A small digital smartwatch giving one soft short confirmation beep, close, no music", "Uhr")
a(P, "snow_kneel", False, 1.5, 3, 3, "Someone kneeling down in deep crusted snow, soft crunch and fabric, very close, no music", "Hinknien, Dinge aufheben")
a(P, "stomach_fear", True, 12, 1, 3, "Very low muffled thudding of a heartbeat heard from inside the body with rushing blood in the ears, slow, no music, seamless loop", "Blutrauschen bei großer Angst")

U = "Zweifel und Unheimliches"
a(U, "pressure_drop", False, 3, 3, 1, "Sudden drop in air pressure, all sound sucked away into a soft low whoosh and then dead silence, like ears closing, no music", "Der Moment, in dem der Wald verstummt")
a(U, "tinnitus", True, 10, 1, 1, "Faint high ringing in the ears, thin steady tone with slight wavering, nothing else, no music, seamless loop", "Ohrenklingeln in der Stille")
a(U, "sub_drone", True, 30, 2, 1, "Very deep dark sub-bass drone, slowly breathing in volume, no melody, no rhythm, felt more than heard, seamless loop", "Etwas ist in der Nähe (unter allem)")
a(U, "reverse_swell", False, 4, 5, 2, "Reversed swelling noise rising out of silence and cutting off abruptly at its peak, airy and metallic, no melody, no music", "Kurz bevor etwas passiert – oder eben nicht")
a(U, "far_scream", False, 4, 3, 2, "A human scream far away in a forest, cut off abruptly in the middle, natural echo, afterwards silence, no music", "Ferner Schrei, bricht ab")
a(U, "far_laugh", False, 3, 3, 2, "A single adult laughing briefly far away among trees, friendly and normal, strangely out of place, natural echo, no music", "Jemand lacht im Wald")
a(U, "far_humming", False, 12, 2, 2, "A woman softly humming a simple slow lullaby far away among trees, no words, fading in and out with the wind, no instruments", "Summen in der Ferne (Geschichte: Stefanie? – Christian entscheidet)")
a(U, "music_box_slow", False, 12, 2, 2, "An old music box playing a simple lullaby far too slowly and slightly out of tune, the mechanism winding down and stopping, close, no other instruments", "Spieluhr, verlangsamt")
a(U, "radio_ghost", False, 6, 5, 1, "Shortwave radio static with fragments of a distorted voice that cannot be understood, swelling and fading, eerie, no music", "Stimmenfetzen im Rauschen")
a(U, "phone_far", False, 6, 2, 2, "An old landline telephone ringing three times somewhere far away in a forest, faint, natural echo, then stopping, no music", "Ein Telefon klingelt im Wald")
a(U, "car_door_far", False, 2, 4, 1, "A car door slamming shut somewhere far away in a quiet forest, single dull thump with echo, no music", "Autotür im Wald (zum zweiten Opel)")
a(U, "car_horn_far", False, 3, 2, 2, "One short car horn somewhere far away in a forest, natural echo, then silence, no music", "Hupe im Wald")
a(U, "engine_idle_far", True, 12, 1, 2, "A car engine idling far away among trees, faint steady hum, slightly muffled by snow, no music, seamless loop", "Motor läuft irgendwo im Wald")
a(U, "swing_creak", True, 8, 1, 2, "An empty child's swing creaking slowly back and forth on rusty chains, outdoors, light wind, no music, seamless loop", "Schaukel")
a(U, "ball_bounce", False, 4, 3, 2, "A rubber ball bouncing down wooden stairs and rolling to a stop on a wooden floor, empty house, no music", "Ein Ball rollt die Treppe herunter")
a(U, "toy_squeak", False, 1, 3, 3, "A rubber squeaky toy being squeezed once, in a quiet empty room, close, no music", "Spielzeug quietscht")
a(U, "hand_bell", False, 2, 4, 2, "A small brass hand bell rung once, clear bright tone ringing out, outdoors, medium distance, no music", "Kleine Glocke")
a(U, "crow_flock", False, 6, 3, 1, "A large flock of crows suddenly taking off together, many wings and loud cawing, then fading into the distance, forest, no music", "Krähenschwarm fliegt auf")
a(U, "snow_up_hiss", True, 10, 1, 3, "Soft granular hissing of fine snow, very quiet and steady, with a strange reversed quality, close, no music, seamless loop", "Zu „Schnee fällt nach oben“")
a(U, "crt_static", True, 10, 1, 2, "An old CRT monitor running, high-pitched whine with soft crackling static, close, no music, seamless loop", "Monitor im Wald")
a(U, "chalk_scratch", False, 2.5, 3, 3, "Chalk scratching slowly on rough stone, a few strokes, in a quiet cave, close, natural reverb, no music", "Strichliste in der Höhle")

WE = "Wetter"
a(WE, "snowfall_quiet", True, 30, 1, 1, "Heavy silent snowfall in a forest, the faint soft patter of flakes on a jacket hood and on branches, everything muffled, no wind, no music, seamless loop", "Es schneit")
a(WE, "blizzard", True, 30, 1, 1, "Violent blizzard in a mountain forest, howling wind, snow hissing past, trees groaning, no music, seamless loop", "Schneesturm")
a(WE, "sleet_window", True, 15, 1, 2, "Sleet and ice pellets hitting a glass window pane, irregular ticking, from inside a quiet room, no music, seamless loop", "Graupel an der Scheibe")
a(WE, "wind_gust_forest", False, 5, 5, 1, "A single strong gust of wind rushing through a spruce forest, approaching, peaking and moving on, no music", "Einzelne Bö läuft durch den Wald")

X = "Handgriffe"
a(X, "tent_zip", False, 2, 3, 2, "A tent zipper being opened slowly, nylon fabric, outdoors, close, no music", "Zelt auf/zu")
a(X, "tent_flap", True, 10, 1, 2, "Nylon tent fabric flapping and snapping in the wind, heard from inside the tent, no music, seamless loop", "Zeltwand im Wind")
a(X, "fire_ignite", False, 3, 3, 1, "A wooden match being struck and catching, then kindling starting to crackle, close, no music", "Feuer anzünden")
a(X, "wood_add", False, 1.5, 4, 2, "A split log being thrown into a stove onto embers, dull thud, sparks crackling, iron door closing, close, no music", "Holz nachlegen")
a(X, "snow_dig", False, 2, 4, 3, "Hands digging into crusted snow, scraping and crunching, close, no music", "Im Schnee graben")
a(X, "bottle_fill", False, 4, 2, 3, "A plastic bottle being filled in a running mountain brook, gurgling rising in pitch as it fills, close, no music", "Flasche am Bach füllen")
a(X, "pot_boil", True, 10, 1, 3, "A pot of water boiling on a wood stove, rolling bubbles and soft hiss of steam, close, no music, seamless loop", "Kochen")
a(X, "can_open", False, 2.5, 3, 2, "A tin can being opened with a hand can opener, metal cutting and lid bending up, close, no music", "Konserve öffnen")
a(X, "paper_rustle", False, 1.5, 5, 2, "An old sheet of paper being unfolded and held, dry rustle, close, no music", "Zettel lesen")
a(X, "camera_charge", False, 2, 2, 2, "An old digital camera flash charging, rising high-pitched capacitor whine ending in a soft beep, close, no music", "Kamerablitz lädt")
a(X, "ladder_climb", True, 6, 1, 3, "Climbing a wooden ladder, hands and boots on rungs, wood creaking under weight, steady pace, close, no music, seamless loop", "Leiter")
a(X, "analyzer_run", True, 12, 1, 2, "A small laboratory analysis device working, soft whirring, quiet ticking relay and a faint electronic warble, close, no music, seamless loop", "Analysegerät arbeitet")
a(X, "analyzer_done", False, 1.5, 2, 2, "A small laboratory device finishing with two soft ascending electronic tones and a mechanical click, close, no music", "Analyse fertig")
a(X, "hide_squeeze", False, 2, 4, 2, "Someone squeezing into a tight wooden wardrobe, clothes hangers clinking softly, fabric brushing, door pulled shut, very close, no music", "Ins Versteck zwängen")

# Stimmen (Sprachausgabe, nicht „Sound Effects“)
V = [
    ("day_call_01", "Hallo? Ist da jemand?", "Frau, etwa 35, freundlich und klar, ruft über 50 m durch den Wald. Kein Hall dazumischen."),
    ("day_call_02", "Hierher! Ich bin hier!", "Dieselbe Stimme, einladend, fast fröhlich."),
    ("day_call_03", "Können Sie mir helfen?", "Dieselbe Stimme, ruhig – zu ruhig für jemanden, der Hilfe braucht."),
    ("day_call_04", "Hallo? Hallo-o?", "Mann, etwa 50, gemütlicher bayerischer Einschlag, ruft wie ein Wanderer."),
    ("day_call_05", "Ich hab mich verlaufen!", "Der Mann, lacht dabei leicht."),
    ("day_call_06", "Christian?", "Die Frau, fragend, nur einmal. (Geschichte: Soll der Wald seinen Namen kennen? – deine Entscheidung)"),
    ("ilse_n3_opel", "(Text steht im Spiel)", "Fehlt noch aus der alten Liste – Ilses Stimme wie bisher."),
    ("radio_crash_hint", "(Text steht im Spiel)", "Fehlt noch aus der alten Liste – Funkstimme wie bisher."),
]

HOWTO = [
    "So gehst du vor",
    "1. ElevenLabs → Sound Effects. Prompt aus Spalte E einfügen (ist englisch – das versteht das Werkzeug am besten).",
    "2. Länge (Duration) auf den Wert aus Spalte D stellen. Höchstens 30 Sekunden sind möglich.",
    "3. Steht in Spalte C „Ja“: den Schalter „Loop“ einschalten. Dann geht das Ende nahtlos in den Anfang über.",
    "4. Aus den Ergebnissen so viele gute behalten, wie in Spalte F steht. Lieber eine weniger als eine schlechte.",
    "5. Datei so nennen wie in Spalte B, hinten durchnummeriert: name_01, name_02 … (mp3 oder wav, beides geht).",
    "6. Zeile abhaken. Alles zusammen als Zip in den Chat laden – ich schneide, gleiche die Lautstärke an und baue es ein.",
    "",
    "Gut zu wissen",
    "• Prio 1 zuerst: Das sind die Klänge mit der größten Wirkung. Prio 3 ist Kür.",
    "• Im Spiel ist ein Klang erst zu hören, wenn ich ihn eingebaut habe – die Liste allein ändert noch nichts.",
    "• Varianten sind der Kern: Das Spiel würfelt bei jedem Abspielen eine Datei und verändert Tonhöhe und Lautstärke leicht.",
    "• Klingt ein Ergebnis nach Musik oder Stimme, obwohl es das nicht soll: „no music, no voices“ ans Ende des Prompts hängen.",
    "• „Prompt influence“ höher stellen, wenn das Ergebnis zu frei ist; niedriger, wenn alle Varianten gleich klingen.",
    "• Hall bitte nicht dazumischen – den Raumklang macht das Spiel selbst (Haus, Höhle, Wald).",
    "• Schleifen dürfen keine auffälligen Einzelereignisse haben (ein Knall alle 20 s fällt beim Wiederholen sofort auf).",
    "• Die Stimmen (zweites Blatt) entstehen mit der Sprachausgabe, nicht mit Sound Effects.",
    "• Der Block „Aufhocker“ lohnt sich erst, wenn du dich für diesen Gegner entschieden hast.",
]

def fname(s):
    n = s["start"]
    last = n + s["var"] - 1
    return "%s_%02d" % (s["id"], n) if s["var"] == 1 else "%s_%02d … _%02d" % (s["id"], n, last)

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "sound_wunschliste.xlsx"
    here = os.path.dirname(os.path.abspath(__file__))
    json.dump({"sounds": S, "voices": V}, open(os.path.join(here, "wishlist_2026_12.json"), "w"), ensure_ascii=False, indent=1)
    from openpyxl import Workbook
    from openpyxl.styles import Alignment, PatternFill, Font
    wb = Workbook()
    ws = wb.active
    ws.title = "Geräusche"
    ws.append(["Erledigt", "Dateiname", "Loop", "Länge (s)", "Prompt (in ElevenLabs einfügen)", "Varianten", "Bereich", "Prio", "Wofür im Spiel"])
    order = sorted(range(len(S)), key=lambda i: (S[i]["prio"], i))
    for i in order:
        s = S[i]
        ws.append([False, fname(s), "Ja" if s["loop"] else "Nein", s["sec"], s["prompt"], s["var"], s["bereich"], s["prio"], s["zweck"]])
    for col, w in zip("ABCDEFGHI", [9, 30, 7, 10, 62, 10, 22, 6, 44]):
        ws.column_dimensions[col].width = w
    fill = PatternFill("solid", fgColor="F3F3F3")
    for c in ws[1]:
        c.fill = fill
        c.font = Font(bold=True)
    for row in ws.iter_rows(min_row=2):
        row[4].alignment = Alignment(wrap_text=True, vertical="top")
        row[8].alignment = Alignment(wrap_text=True, vertical="top")
        for k in (0, 1, 2, 3, 5, 6, 7):
            row[k].alignment = Alignment(vertical="top")
    ws.freeze_panes = "A2"
    v = wb.create_sheet("Stimmen")
    v.append(["Erledigt", "Dateiname", "Text", "Sprechweise"])
    for n, t, d in V:
        v.append([False, n, t, d])
    for col, w in zip("ABCD", [9, 22, 30, 70]):
        v.column_dimensions[col].width = w
    for c in v[1]:
        c.fill = fill
        c.font = Font(bold=True)
    for row in v.iter_rows(min_row=2):
        row[3].alignment = Alignment(wrap_text=True, vertical="top")
    h = wb.create_sheet("Anleitung")
    for line in HOWTO:
        h.append([line])
    h.column_dimensions["A"].width = 120
    h["A1"].font = Font(bold=True)
    h["A9"].font = Font(bold=True)
    wb.save(out)
    files = sum(s["var"] for s in S)
    print(len(S), "Klänge,", files, "Dateien,", sum(1 for s in S if s["loop"]), "Schleifen,", sum(1 for s in S if s["prio"] == 1), "mit Prio 1, Stimmen", len(V))
