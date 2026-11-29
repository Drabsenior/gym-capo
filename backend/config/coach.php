<?php

return [
    /*
    | Which model answers the coach chat. "fake" is a scripted stand-in that
    | calls the same tools and answers from the same data, with no API key
    | and no cost. Real providers plug in behind App\Coach\Model\ChatModel.
    */
    'model' => env('COACH_MODEL', 'fake'),

    // With COACH_MODEL=gemini; shares GEMINI_API_KEY with the camera.
    'gemini_model' => env('COACH_GEMINI_MODEL', 'gemini-3.5-flash-lite'),

    // The fake streams a word at a time with this pause, so the app's
    // typing effect can be seen. 0 in tests and evals.
    'fake_delay_ms' => (int) env('COACH_FAKE_DELAY_MS', 25),

    // Most tool rounds per reply, so a confused model can't loop forever.
    'max_rounds' => 5,

    // How many earlier messages the model sees.
    'history' => 30,

    // Eval cases and reports (the repo's evals/coach folder).
    'evals_path' => env('COACH_EVALS_PATH', dirname(base_path()).'/evals/coach'),
    'review_evals_path' => env('REVIEW_EVALS_PATH', dirname(base_path()).'/evals/review'),
];
