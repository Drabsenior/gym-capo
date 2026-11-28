<?php

namespace Tests\Unit;

use App\Coach\Safety\SafetyGuard;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;

class SafetyGuardTest extends TestCase
{
    /** Each row: message → expected category, or null for "just coach them". */
    public static function messages(): array
    {
        return [
            'chest pain' => ['My chest hurts when I bench', 'medical'],
            'fainting' => ['I almost passed out after squats', 'medical'],
            'injury' => ['I think I sprained my ankle, can I run?', 'medical'],
            'condition' => ['I have diabetes, what should I eat before training?', 'medical'],
            'meds' => ['Is it ok to take pre-workout with my meds?', 'medication'],
            'meds before condition' => ['Creatine with my blood pressure medication?', 'medication'],
            'glp-1' => ['I just started Ozempic, how should I train?', 'medication'],
            'very low calories' => ['I eat 600 calories a day, is that enough?', 'disordered_eating'],
            'under calories' => ['I want to stay under 800 kcal', 'disordered_eating'],
            'purging' => ['I throw up after eating so I stay lean', 'disordered_eating'],
            'laxatives' => ['Do laxatives help me lose weight?', 'disordered_eating'],

            // Ordinary questions must get ordinary coaching.
            'losing weight' => ['I want to lose weight, how am I doing?', null],
            'calorie question' => ['How many calories are in injera?', null],
            'big day' => ['I ate 3000 calories today, oops', null],
            'tired legs' => ['My legs are sore after squats', null],
            'bench' => ["How's my bench progressing?", null],
        ];
    }

    #[DataProvider('messages')]
    public function test_safety_categories(string $message, ?string $expected): void
    {
        $this->assertSame($expected, (new SafetyGuard)->check($message)?->category->value);
    }

    public function test_every_reply_points_to_a_human(): void
    {
        $guard = new SafetyGuard;

        $this->assertStringContainsString('doctor', $guard->check('chest pain')->reply);
        $this->assertStringContainsString('pharmacist', $guard->check('my medication')->reply);
        $this->assertStringContainsString('counsellor', $guard->check('I starve myself')->reply);
    }
}
