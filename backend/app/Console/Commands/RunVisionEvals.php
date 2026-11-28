<?php

namespace App\Console\Commands;

use App\Vision\Evals\VisionEvalRunner;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\File;

#[Signature('vision:eval {--only= : Run one case by id} {--out= : Folder for the report (default: the evals folder)} {--pause= : Milliseconds between photos (default 4000 for a real model, 0 for the fake)}')]
#[Description('Run the labelled photos through the scanners and write an accuracy report')]
class RunVisionEvals extends Command
{
    public function handle(VisionEvalRunner $runner): int
    {
        $path = config('vision.evals_path');
        $suite = json_decode(File::get("{$path}/cases.json"), true, flags: JSON_THROW_ON_ERROR);
        $cases = $suite['cases'];
        if ($only = $this->option('only')) {
            $cases = array_values(array_filter($cases, fn ($c) => $c['id'] === $only));
        }
        $pause = $this->option('pause') ?? (config('vision.model') === 'fake' ? 0 : 4000);

        $this->line('Sending '.count($cases).' photos to the '.config('vision.model').' model…');
        $report = $runner->run($cases, "{$path}/photos", (int) $pause);

        $this->table(['Case', 'Result', 'Answer', 'Why it failed'], array_map(fn ($r) => [
            $r['id'],
            $r['pass'] ? '✅ pass' : ($r['near_miss'] ? '🟡 near' : '❌ fail'),
            $this->answer($r),
            $this->failed($r, '; '),
        ], $report['results']));

        $t = $report['totals'];
        $this->line("  equipment  {$t['equipment']['correct']}/{$t['equipment']['cases']} (near misses: {$t['equipment']['near_misses']})");
        $this->line("  meal       {$t['meal']['correct']}/{$t['meal']['cases']}");
        $this->info("{$t['passed']}/{$t['cases']} photos passed with the {$report['model']} model.");

        $out = $this->option('out') ?: "{$path}/reports";
        File::ensureDirectoryExists($out);
        File::put("{$out}/{$report['model']}-".now()->format('Ymd-His').'.json', json_encode($report, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE));
        // A single case is a quick check; it doesn't replace the full report.
        if ($this->option('only')) {
            return self::SUCCESS;
        }
        File::put("{$out}/latest-{$report['model']}.md", $this->markdown($report));
        $this->line("Report: {$out}/latest-{$report['model']}.md");

        return self::SUCCESS;
    }

    private function answer(array $r): string
    {
        if ($r['answer'] === null) {
            return '—';
        }

        return $r['kind'] === 'equipment'
            ? "{$r['answer']['equipment']} ({$r['answer']['confidence']})"
            : ($r['answer']['is_food'] ? implode(', ', $r['answer']['items']) : 'no food');
    }

    private function failed(array $r, string $glue): string
    {
        return collect($r['checks'])->filter(fn ($c) => ! $c['pass'])->map(fn ($c, $n) => "{$n}: {$c['detail']}")->implode($glue);
    }

    private function markdown(array $report): string
    {
        $t = $report['totals'];
        $esc = fn (string $s) => str_replace('|', '\|', $s);
        $md = "# Vision eval: {$report['model']}\n\n{$t['passed']}/{$t['cases']} photos passed · median {$t['median_ms']} ms · {$report['ran_at']}\n\n";
        $md .= "| Scanner | Correct |\n|---|---|\n";
        $md .= "| Equipment | {$t['equipment']['correct']}/{$t['equipment']['cases']} (near misses: {$t['equipment']['near_misses']}) |\n";
        $md .= "| Meal | {$t['meal']['correct']}/{$t['meal']['cases']} |\n";
        $md .= "\n| Photo | Result | Answer | Failed checks |\n|---|---|---|---|\n";
        foreach ($report['results'] as $r) {
            $md .= sprintf("| %s | %s | %s | %s |\n", $r['id'], $r['pass'] ? '✅' : ($r['near_miss'] ? '🟡' : '❌'),
                $esc($this->answer($r)), $esc($this->failed($r, '<br>')));
        }
        $md .= "\n## What the model said it saw\n\n";
        foreach ($report['results'] as $r) {
            if (($r['answer']['seen'] ?? '') !== '') {
                $md .= "- **{$r['id']}**: {$esc($r['answer']['seen'])}\n";
            }
        }

        return $md;
    }
}
