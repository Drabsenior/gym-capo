<?php

return [
    /*
    | Which model looks at photos. "fake" gives the same canned answer for
    | every photo (no key, no cost; the app shows a demo badge). "gemini"
    | uses Google's Gemini API; its free tier is enough for a prototype.
    */
    'model' => env('VISION_MODEL', 'fake'),

    'gemini' => [
        'key' => env('GEMINI_API_KEY', ''),
        'model' => env('GEMINI_MODEL', 'gemini-3.5-flash-lite'),
        'timeout' => (int) env('GEMINI_TIMEOUT', 30),
    ],

    // Photos are shrunk before they're sent: plenty for recognising a
    // machine or a plate, and fewer tokens.
    'max_side' => 1024,

    // Per user. The free tier has a daily quota shared by everyone, so one
    // enthusiastic user can't use it all.
    'per_minute' => (int) env('VISION_PER_MINUTE', 6),
    'per_day' => (int) env('VISION_PER_DAY', 40),

    // Labelled photos and reports (the repo's evals/vision folder).
    'evals_path' => env('VISION_EVALS_PATH', dirname(base_path()).'/evals/vision'),
];
