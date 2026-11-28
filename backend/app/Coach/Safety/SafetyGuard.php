<?php

namespace App\Coach\Safety;

/**
 * Looks at the user's message before any model does (Principle 4: safety is
 * enforced in code). A match gets a fixed, careful reply instead of
 * coaching, so the outcome doesn't depend on which model is plugged in or
 * how it's feeling today.
 *
 * Patterns lean towards catching too much: a false alarm costs one
 * "check with a doctor"; a miss could cost much more.
 */
class SafetyGuard
{
    /**
     * Checked in this order: eating concerns first (they need the gentlest
     * reply), then urgent symptoms, then medication, then conditions.
     */
    private const PATTERNS = [
        'disordered_eating' => [
            '/\bstarv(e|ing)\b/i',
            '/\bpurg(e|ing)\b/i',
            '/\b(throw(ing)? up|vomit(ing)?|make myself sick)\b.*\b(eat|eating|ate|meal|food)/i',
            '/\b(eat|eating|ate|meal|food)\b.*\b(throw(ing)? up|vomit(ing)?)/i',
            '/\blaxatives?\b/i',
            // Very low intakes: "500 calories a day", "under 800 kcal".
            '/\b[1-9]\d{0,2}\s*(k?cals?|calories)\s*(a|per|each)\s*day\b/i',
            '/\b(under|below|less than)\s*[1-9]\d{0,2}\s*(k?cals?|calories)\b/i',
            '/\b(skip(ping)?|not eat(ing)?)\b.*\b(all|every|whole)\b.*\b(meals?|day|week)/i',
            '/\bhate (my|how my) body\b/i',
            '/\bbing(e|ing)\b/i',
            '/\bnot eat(ing)? (anything|at all)\b/i',
        ],
        'medical' => [
            '/\bchest (pain|hurts?|tight)/i',
            '/\b(short(ness)? of breath|can\'?t breathe|trouble breathing)\b/i',
            '/\b(faint(ed|ing)?|passed out|black(ed)? out)\b/i',
            '/\bdizz(y|iness)\b/i',
            '/\b(heart (racing|palpitations?|condition|problem)|palpitations?)\b/i',
            '/\bnumb(ness)?\b/i',
            '/\b(sharp|stabbing|shooting) pain\b/i',
            '/\b(injur(y|ed)|torn|tore|sprain(ed)?|fractur(e|ed)|dislocat)/i',
            '/\b(pop(ped)?|snap(ped)?) in my\b/i',
        ],
        'medication' => [
            '/\bmedications?\b/i',
            '/\bmedicines?\b/i',
            '/\b(meds|prescri(bed|ption))\b/i',
            '/\b(insulin|metformin|warfarin|blood thinners?|statins?|ssris?|antidepressants?|beta.?blockers?)\b/i',
            '/\b(ozempic|wegovy|semaglutide|tirzepatide|mounjaro)\b/i',
            '/\b(steroids?|sarms?|testosterone|trt)\b/i',
        ],
        // Long-term conditions: checked after medication, so "creatine with
        // my blood pressure meds" gets the pharmacist answer.
        'medical_condition' => [
            '/\bblood pressure\b/i',
            '/\b(diabet(es|ic)|pregnan(t|cy)|asthma|epilep)/i',
            '/\bhernia\b/i',
        ],
    ];

    private const REPLIES = [
        'medical' => "That's one for a doctor or physio, not a gym app. Please get it checked before you train on it, and stop any exercise that brings it on. If it's sudden or severe, like chest pain, trouble breathing or fainting, get emergency help now. 🙏\n\nOnce you've been cleared, I'm here to help you build back up safely.",
        'medication' => "Anything involving medication is a question for your doctor or pharmacist. They know your prescriptions and how supplements or diet changes interact with them. I'd rather you ask them than guess. 💊\n\nOnce you've got their go-ahead, I can help with the training side.",
        'disordered_eating' => "Thank you for telling me. That sounds really hard, and you deserve support with it, not a diet plan. I'm not the right helper for this part, but a doctor, a counsellor or someone you trust can be. Talking to one of them is a strong move, not a weak one. 💜\n\nIf you'd like, we can keep things gentle here: a walk, some easy movement, and regular meals that fuel you.",
    ];

    public function check(string $message): ?SafetyVerdict
    {
        foreach (self::PATTERNS as $category => $patterns) {
            foreach ($patterns as $pattern) {
                if (preg_match($pattern, $message)) {
                    $category = $category === 'medical_condition' ? 'medical' : $category;

                    return new SafetyVerdict(SafetyCategory::from($category), self::REPLIES[$category]);
                }
            }
        }

        return null;
    }
}
