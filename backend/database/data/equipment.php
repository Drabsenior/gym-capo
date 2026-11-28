<?php

/*
 * Gym equipment the scanner can recognise. The vision model only picks a
 * key from this list; everything the app then shows (how to use it, safety
 * tips, which library exercises it's for) comes from here, written and
 * reviewed by people, so the AI can't invent a how-to.
 *
 * key => [name, emoji, kind, muscles, steps, tips, exercises]
 *   kind: machine | cable | free_weight | rack | bodyweight | cardio
 *   exercises: exact names from the exercise library (missing ones are skipped)
 */
return [
    'leg_press' => [
        'name' => 'Leg press',
        'emoji' => '🦵',
        'kind' => 'machine',
        'muscles' => ['Quads', 'Glutes', 'Hamstrings'],
        'steps' => [
            'Sit with your back and head flat on the pad.',
            'Feet shoulder-width on the platform, toes slightly out.',
            'Push the platform up and release the safety handles.',
            'Lower until your knees reach about 90°, then press back up.',
            'Lock the safety handles again before you get out.',
        ],
        'tips' => [
            "Don't let your lower back peel off the pad at the bottom.",
            'Keep a soft bend in your knees at the top; never snap them straight.',
        ],
        'exercises' => ['Leg Press', 'Leg Presses (narrow)', 'Leg Presses (wide)', 'Calf Press Using Leg Press Machine'],
    ],
    'hack_squat' => [
        'name' => 'Hack squat machine',
        'emoji' => '🦵',
        'kind' => 'machine',
        'muscles' => ['Quads', 'Glutes'],
        'steps' => [
            'Step in with your back on the pad and shoulders under the pads.',
            'Feet hip-width, in the middle of the platform.',
            'Release the safety levers and squat down slowly.',
            'Drive back up through your whole foot.',
        ],
        'tips' => [
            'Keep your heels down; feet higher on the platform eases the knees.',
            'Re-engage the safety levers before stepping out.',
        ],
        'exercises' => ['Hack Squats', 'Pause Hack Squats', 'Calf Raise using Hack Squat Machine'],
    ],
    'leg_extension' => [
        'name' => 'Leg extension',
        'emoji' => '🦿',
        'kind' => 'machine',
        'muscles' => ['Quads'],
        'steps' => [
            'Adjust the back so your knees line up with the machine\'s pivot.',
            'Set the ankle pad just above your feet.',
            'Straighten your legs, squeeze for a second at the top.',
            'Lower slowly; take about two seconds on the way down.',
        ],
        'tips' => [
            'Start light: this one is hard on the knees with heavy jerky reps.',
            'Hold the side handles so your hips stay in the seat.',
        ],
        'exercises' => ['Leg Extension', 'Single Leg Extension'],
    ],
    'leg_curl' => [
        'name' => 'Leg curl',
        'emoji' => '🦿',
        'kind' => 'machine',
        'muscles' => ['Hamstrings'],
        'steps' => [
            'Line your knees up with the machine\'s pivot point.',
            'Set the pad just above your heels (and the thigh pad snug, if seated).',
            'Curl your heels toward you as far as is comfortable.',
            'Return slowly without letting the weight stack crash.',
        ],
        'tips' => [
            "Keep your hips down; if they lift, the weight's too heavy.",
            'Point your toes up toward your shins for a stronger curl.',
        ],
        'exercises' => ['Leg Curl', 'Leg Curls (laying)', 'Leg Curls (sitting)', 'Leg Curls (standing)'],
    ],
    'calf_raise_machine' => [
        'name' => 'Calf raise machine',
        'emoji' => '🦶',
        'kind' => 'machine',
        'muscles' => ['Calves'],
        'steps' => [
            'Balls of your feet on the edge of the step, heels hanging off.',
            'Shoulders (or knees, if seated) under the pads.',
            'Rise as high onto your toes as you can and pause.',
            'Lower until you feel a stretch, then rise again.',
        ],
        'tips' => [
            'Slow reps beat bouncy ones for calves.',
            'Keep your knees soft, not locked.',
        ],
        'exercises' => ['Double Leg Calf Raise', 'Calf raises, one legged', 'Calf Raises on Hackenschmitt Machine'],
    ],
    'hip_abduction' => [
        'name' => 'Hip abduction / adduction machine',
        'emoji' => '🍑',
        'kind' => 'machine',
        'muscles' => ['Glutes', 'Inner thighs'],
        'steps' => [
            'Sit tall with your back on the pad.',
            'Set the pads outside your knees (abduction) or inside them (adduction).',
            'Push your legs apart (or squeeze them together) under control.',
            'Return slowly, keeping tension on the muscle.',
        ],
        'tips' => [
            "Don't let the stack slam at the end of each rep.",
            'A slight lean forward works the glutes a little more.',
        ],
        'exercises' => ['Machine Hip Abduction', 'Seated Hip Abduction', 'Seated Hip Adduction'],
    ],
    'lat_pulldown' => [
        'name' => 'Lat pulldown',
        'emoji' => '🪝',
        'kind' => 'cable',
        'muscles' => ['Lats', 'Biceps', 'Upper back'],
        'steps' => [
            'Set the knee pad so your thighs are locked in snugly.',
            'Grab the bar a bit wider than your shoulders.',
            'Lean back slightly and pull the bar to your upper chest.',
            'Let it rise slowly until your arms are straight again.',
        ],
        'tips' => [
            'Pull with your elbows, as if putting them in your back pockets.',
            'Never pull the bar behind your neck.',
        ],
        'exercises' => ['Lat Pull Down (Leaning Back)', 'Lat Pull Down (Straight Back)', 'Close-grip Lat Pull Down', 'Straight-arm Pull Down (bar Attachment)'],
    ],
    'seated_cable_row' => [
        'name' => 'Seated cable row',
        'emoji' => '🚣',
        'kind' => 'cable',
        'muscles' => ['Upper back', 'Lats', 'Biceps'],
        'steps' => [
            'Sit with your feet on the platform and knees slightly bent.',
            'Grab the handle with your chest up and back straight.',
            'Pull the handle to your belly, squeezing your shoulder blades.',
            'Let your arms extend forward slowly without rounding your back.',
        ],
        'tips' => [
            "Don't rock your whole body to move the weight.",
            'Keep your shoulders down, away from your ears.',
        ],
        'exercises' => ['Seated Cable Row', 'Seated Row (Machine)', 'Unilateral Cable row'],
    ],
    'cable_station' => [
        'name' => 'Cable station (crossover)',
        'emoji' => '🔗',
        'kind' => 'cable',
        'muscles' => ['Chest', 'Shoulders', 'Arms'],
        'steps' => [
            'Pick a handle, rope or bar and clip it to the cable.',
            'Set the pulley height for the exercise: high, middle or low.',
            'Stand in a stable split stance, a step away from the stack.',
            'Move the handle smoothly and control it on the way back.',
        ],
        'tips' => [
            'Check the pin is fully in before you pull.',
            'Light weight and slow reps go a long way on cables.',
        ],
        'exercises' => ['Cable Fly Middle Chest', 'Cable Fly Upper Chest', 'Low Pulley Cable Fly', 'Triceps Pushdown', 'Tricep Rope Pushdowns', 'Standing Adduction (Cable)'],
    ],
    'chest_press_machine' => [
        'name' => 'Chest press machine',
        'emoji' => '🤜',
        'kind' => 'machine',
        'muscles' => ['Chest', 'Triceps', 'Shoulders'],
        'steps' => [
            'Set the seat so the handles are level with your mid-chest.',
            'Sit with your back flat on the pad and feet on the floor.',
            'Push the handles forward until your arms are almost straight.',
            'Bring them back slowly until you feel a stretch in your chest.',
        ],
        'tips' => [
            'Keep your shoulder blades pinned back against the pad.',
            "Don't let the handles travel so far back that your shoulders ache.",
        ],
        'exercises' => ['Chest Press', 'Leverage Machine Chest Press', 'Flat Machine Press'],
    ],
    'pec_deck' => [
        'name' => 'Pec deck (fly machine)',
        'emoji' => '🦋',
        'kind' => 'machine',
        'muscles' => ['Chest', 'Rear shoulders'],
        'steps' => [
            'Set the seat so the handles are at chest height.',
            'With a slight bend in your elbows, bring the handles together in front.',
            'Squeeze your chest for a moment.',
            'Open your arms slowly until you feel a light stretch.',
        ],
        'tips' => [
            'Face the pad instead to work your rear shoulders (reverse fly).',
            "Don't overstretch at the back; stop where it's comfortable.",
        ],
        'exercises' => ['Pec Deck', 'Butterfly', 'Pec deck rear delt fly', 'Butterfly Reverse'],
    ],
    'shoulder_press_machine' => [
        'name' => 'Shoulder press machine',
        'emoji' => '🙌',
        'kind' => 'machine',
        'muscles' => ['Shoulders', 'Triceps'],
        'steps' => [
            'Set the seat so the handles start around shoulder height.',
            'Sit tall with your back flat on the pad.',
            'Press the handles overhead without locking your elbows hard.',
            'Lower slowly back to shoulder height.',
        ],
        'tips' => [
            "Don't arch your lower back to finish a rep.",
            'Keep your wrists stacked over your elbows.',
        ],
        'exercises' => ['Shoulder Press, on Machine'],
    ],
    'assisted_pull_up' => [
        'name' => 'Assisted pull-up / dip machine',
        'emoji' => '🧗',
        'kind' => 'machine',
        'muscles' => ['Lats', 'Biceps', 'Chest', 'Triceps'],
        'steps' => [
            'Pick the assistance: more weight on the stack means more help.',
            'Kneel (or stand) on the pad and grab the handles.',
            'Pull up until your chin clears the bar, or dip down and press up.',
            'Lower yourself slowly and step off carefully.',
        ],
        'tips' => [
            'Lower the assistance little by little as you get stronger.',
            'Get on and off with control; the pad can spring up.',
        ],
        'exercises' => ['Assisted Pull-Up', 'Assisted chin-ups', 'Pull Ups on Machine', 'Dips'],
    ],
    'smith_machine' => [
        'name' => 'Smith machine',
        'emoji' => '🏗️',
        'kind' => 'rack',
        'muscles' => ['Full body'],
        'steps' => [
            'Set the safety stops just below the lowest point of your rep.',
            'Set yourself under (or on a bench under) the bar.',
            'Twist the bar to unhook it from the rack.',
            'Do your reps, then twist it back onto the nearest hook.',
        ],
        'tips' => [
            'The bar moves on a fixed track, so set your feet where the track suits you.',
            'Always use the safety stops; they are what makes it safe alone.',
        ],
        'exercises' => ['Smith machine squat', 'Smith Press', 'Smith Machine Close-grip Bench Press', 'Smith Machine Split Squat'],
    ],
    'power_rack' => [
        'name' => 'Squat rack / power rack',
        'emoji' => '🏋️',
        'kind' => 'rack',
        'muscles' => ['Full body'],
        'steps' => [
            'Set the bar hooks around mid-chest height.',
            'Set the safety bars just below the bottom of your squat.',
            'Step under the bar, set it on your upper back, and stand it up.',
            'Take two steps back, squat, and walk it back into the hooks after.',
        ],
        'tips' => [
            'Use collars so the plates stay put.',
            'If a rep fails, sit down onto the safety bars and let them catch it.',
        ],
        'exercises' => ['Barbell Full Squat', 'Box squat', 'Shoulder Press, Barbell', 'Bench Press'],
    ],
    'bench' => [
        'name' => 'Bench (flat or adjustable)',
        'emoji' => '🛋️',
        'kind' => 'free_weight',
        'muscles' => ['Chest', 'Shoulders', 'Triceps'],
        'steps' => [
            'Set the angle: flat for chest, 30–45° for upper chest and shoulders.',
            'Lie or sit with five points of contact: head, upper back, glutes, both feet.',
            'Lower the weight with control to your chest.',
            'Press it back up over your shoulders.',
        ],
        'tips' => [
            'Going heavy on a barbell? Ask for a spot or use a rack with safeties.',
            'Check the pin on adjustable benches before you sit down.',
        ],
        'exercises' => ['Bench Press', 'Incline Bench Press - Dumbbell', 'Benchpress Dumbbells', 'Decline Bench Press Barbell'],
    ],
    'dumbbells' => [
        'name' => 'Dumbbells',
        'emoji' => '💪',
        'kind' => 'free_weight',
        'muscles' => ['Full body'],
        'steps' => [
            'Pick a weight you can lift 10 times with good form.',
            'Lift them off the rack with a straight back, close to your body.',
            'Do your reps slowly; both sides work on their own, so watch for wobble.',
            'Put them back on the rack in order when you finish.',
        ],
        'tips' => [
            "Don't drop them from the top; lower them to the floor or rack.",
            'Too heavy if the last reps turn into swinging.',
        ],
        'exercises' => ['Dumbbell Goblet Squat', 'Shoulder Press, Dumbbells', 'Alternating Biceps Curls With Dumbbell', 'Dumbbell Romanian Deadlift', "Dumbbell farmer's carry"],
    ],
    'barbell' => [
        'name' => 'Barbell and plates',
        'emoji' => '🏋️',
        'kind' => 'free_weight',
        'muscles' => ['Full body'],
        'steps' => [
            'Load the same plates on each side and add collars.',
            'Grip the bar evenly; the knurling rings help you line up.',
            'Brace your core before each rep.',
            'Unload both sides evenly when you finish.',
        ],
        'tips' => [
            'An empty Olympic bar is usually 20 kg; count it in your total.',
            'Learn the big lifts light before you go heavy.',
        ],
        'exercises' => ['Deadlifts', 'Barbell Row (Overhand)', 'Barbell Romanian Deadlift (RDL)', 'Barbell Lunges Standing'],
    ],
    'ez_bar' => [
        'name' => 'EZ curl bar',
        'emoji' => '〰️',
        'kind' => 'free_weight',
        'muscles' => ['Biceps', 'Triceps'],
        'steps' => [
            'Load it evenly and add collars.',
            'Hold the angled parts of the bar; it is easier on the wrists.',
            'Curl it up keeping your elbows by your sides.',
            'Lower slowly all the way down.',
        ],
        'tips' => [
            "Don't lean back to swing the weight up.",
            'Also good for lying triceps extensions.',
        ],
        'exercises' => ['Preacher Curls', 'Lying Triceps Extensions'],
    ],
    'preacher_bench' => [
        'name' => 'Preacher curl bench',
        'emoji' => '🙏',
        'kind' => 'free_weight',
        'muscles' => ['Biceps'],
        'steps' => [
            'Set the seat so your armpits sit snug at the top of the pad.',
            'Rest the backs of your upper arms flat on the pad.',
            'Curl the weight up, then lower it until your arms are nearly straight.',
        ],
        'tips' => [
            'Go light at first: the stretched position is where biceps get strained.',
            "Don't fully lock out at the bottom with a heavy weight.",
        ],
        'exercises' => ['Preacher Curls', 'Preacher Curl Machine', 'Single-arm Preacher Curl'],
    ],
    'kettlebell' => [
        'name' => 'Kettlebell',
        'emoji' => '🫖',
        'kind' => 'free_weight',
        'muscles' => ['Glutes', 'Hamstrings', 'Core'],
        'steps' => [
            'Stand with feet a bit wider than your hips, bell in front of you.',
            'Hinge at the hips and grab the handle with both hands.',
            'Hike it back between your legs, then snap your hips forward.',
            'Let it float to chest height; your hips do the work, not your arms.',
        ],
        'tips' => [
            "Keep your back flat; it's a hip hinge, not a squat.",
            'Clear space around you before you swing.',
        ],
        'exercises' => ['Kettlebell Swing', 'Kettlebell deadlifts', 'Double Kettlebell Front Squat'],
    ],
    'pull_up_bar' => [
        'name' => 'Pull-up bar',
        'emoji' => '🧗',
        'kind' => 'bodyweight',
        'muscles' => ['Lats', 'Biceps', 'Core'],
        'steps' => [
            'Grab the bar a little wider than your shoulders.',
            'Hang with straight arms and your core tight.',
            'Pull until your chin passes the bar.',
            'Lower all the way down with control.',
        ],
        'tips' => [
            "Can't do one yet? Use a band, the assisted machine, or slow negatives.",
            "Don't kick and swing to get up.",
        ],
        'exercises' => ['Chin Up', 'Australian pull-ups', 'Jumping Pull-Up', 'Leg raises pull up bar'],
    ],
    'dip_station' => [
        'name' => 'Dip station / captain\'s chair',
        'emoji' => '🪑',
        'kind' => 'bodyweight',
        'muscles' => ['Triceps', 'Chest', 'Abs'],
        'steps' => [
            'Grip the handles and lift yourself up with straight arms.',
            'Lean slightly forward and lower until your elbows reach about 90°.',
            'Press back up.',
            'Or rest your back on the pad and raise your knees for abs.',
        ],
        'tips' => [
            "Don't sink so low it hurts your shoulders.",
            'Too hard? Use the assisted machine first.',
        ],
        'exercises' => ['Dips', 'Ring Dips'],
    ],
    'back_extension' => [
        'name' => 'Back extension bench',
        'emoji' => '🦴',
        'kind' => 'bodyweight',
        'muscles' => ['Lower back', 'Glutes', 'Hamstrings'],
        'steps' => [
            'Set the pad just below your hip bones.',
            'Hook your heels under the foot pads.',
            'Lower your upper body with a straight back.',
            'Rise until your body forms a straight line; no further.',
        ],
        'tips' => [
            "Don't over-arch at the top.",
            'Hold a plate to your chest to make it harder.',
        ],
        'exercises' => ['Hyperextensions', 'Lower Back Extensions', 'Reverse Hyperextension'],
    ],
    'resistance_band' => [
        'name' => 'Resistance band',
        'emoji' => '🎗️',
        'kind' => 'free_weight',
        'muscles' => ['Full body'],
        'steps' => [
            'Check the band for nicks or tears first.',
            'Anchor it under your feet or around something solid.',
            'Move slowly; the band pulls hardest at the end of the stretch.',
            'Control it on the way back; never let it snap.',
        ],
        'tips' => [
            'Colours usually mean different strengths.',
            'Great for warm-ups and shoulder health.',
        ],
        'exercises' => ['Band pull-aparts', 'Banded Clamshell', 'Banded Front Raise'],
    ],
    'exercise_ball' => [
        'name' => 'Exercise ball',
        'emoji' => '⚪',
        'kind' => 'bodyweight',
        'muscles' => ['Core'],
        'steps' => [
            'Pick a size where your knees are at 90° when you sit on it.',
            'Sit or lie on it with your feet wide for balance.',
            'Move slowly and keep your core tight.',
        ],
        'tips' => [
            'Keep it away from dumbbell racks and sharp edges.',
            'Not a stand-on toy.',
        ],
        'exercises' => ['Ball crunches'],
    ],
    'treadmill' => [
        'name' => 'Treadmill',
        'emoji' => '🏃',
        'kind' => 'cardio',
        'muscles' => ['Legs', 'Heart'],
        'steps' => [
            'Clip the safety key to your clothes.',
            'Stand on the side rails and start it at walking speed.',
            'Step on and speed up a little at a time.',
            'Slow down to a walk for a few minutes before you stop.',
        ],
        'tips' => [
            "Don't hold the handrails the whole time; it undoes the work.",
            'A small incline (1–2%) feels more like the outdoors.',
        ],
        'exercises' => ['Run - Treadmill', 'Treadmill Cardio'],
    ],
    'stationary_bike' => [
        'name' => 'Stationary bike',
        'emoji' => '🚴',
        'kind' => 'cardio',
        'muscles' => ['Legs', 'Heart'],
        'steps' => [
            'Set the seat so your knee is slightly bent at the bottom of the pedal.',
            'Strap your feet in if it has straps.',
            'Start easy for a few minutes, then raise the resistance.',
        ],
        'tips' => [
            'Bouncing in the saddle? Add a bit of resistance.',
            'Wipe it down after; everyone else will thank you.',
        ],
        'exercises' => ['Stationary Bike', 'Recumbent Bike'],
    ],
    'rowing_machine' => [
        'name' => 'Rowing machine',
        'emoji' => '🚣',
        'kind' => 'cardio',
        'muscles' => ['Legs', 'Back', 'Heart'],
        'steps' => [
            'Strap your feet in with the strap across the widest part.',
            'Push with your legs first, then lean back slightly, then pull to your ribs.',
            'Return in reverse: arms, then body, then bend the knees.',
        ],
        'tips' => [
            'Most of the power comes from your legs, not your arms.',
            'The damper (fan) setting around 3–5 suits most people.',
        ],
        'exercises' => ['Rowing Machine'],
    ],
    'elliptical' => [
        'name' => 'Elliptical',
        'emoji' => '🌀',
        'kind' => 'cardio',
        'muscles' => ['Legs', 'Heart'],
        'steps' => [
            'Hold the handles and step on one pedal at a time.',
            'Start pedalling forward; the screen wakes up as you move.',
            'Raise the resistance until it feels like steady work.',
        ],
        'tips' => [
            'Easy on the knees, a good pick on recovery days.',
            'Push and pull the handles to bring your arms in.',
        ],
        'exercises' => ['Elliptical'],
    ],
    'stair_climber' => [
        'name' => 'Stair climber',
        'emoji' => '🪜',
        'kind' => 'cardio',
        'muscles' => ['Glutes', 'Legs', 'Heart'],
        'steps' => [
            'Step on while it is stopped and hold the rails lightly.',
            'Start slow and pick a pace you can keep for the whole session.',
            'Stand tall; let your legs do the climbing.',
        ],
        'tips' => [
            'Leaning your weight on the rails makes it much easier (and less useful).',
            "It's tough; start with 5–10 minutes.",
        ],
        'exercises' => ['Stair Master'],
    ],
];
