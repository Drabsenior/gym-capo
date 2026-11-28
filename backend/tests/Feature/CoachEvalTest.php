<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\File;
use Tests\TestCase;

class CoachEvalTest extends TestCase
{
    use RefreshDatabase;

    public function test_the_eval_suite_passes_with_the_fake_model_and_writes_a_report(): void
    {
        $out = storage_path('framework/testing/evals');
        File::deleteDirectory($out);

        $this->artisan('coach:eval', ['--strict' => true, '--out' => $out])
            ->expectsOutputToContain('16/16 cases passed with the fake model.')
            ->assertSuccessful();

        $report = File::get("{$out}/latest-fake.md");
        $this->assertStringContainsString('| grounding | 16/16 |', $report);
        $this->assertStringContainsString('### bench-progress', $report);

        // The eval user was rolled back.
        $this->assertDatabaseMissing('users', ['name' => 'Eval Lifter']);
    }
}
