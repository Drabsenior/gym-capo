<?php

namespace App\Console\Commands;

use App\Review\Evals\ReviewEvalRunner;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\File;

#[Signature('review:eval {--only= : Run one case by id} {--out= : Folder for the report} {--pause= : Milliseconds between cases (default 6000 for a real model)}')]
#[Description('Write weekly reviews for tricky weeks and grade them')]
class RunReviewEvals extends Command
{
    public function handle(ReviewEvalRunner $runner): int
    {
        $path = config('coach.review_evals_path');
        $cases = json_decode(File::get("{$path}/cases.json"), true, flags: JSON_THROW_ON_ERROR)['cases'];
        if ($only = $this->option('only')) {
            $cases = array_values(array_filter($cases, fn ($c) => $c['id'] === $only));
        }
        $pause = $this->option('pause') ?? (config('coach.model') === 'fake' ? 0 : 6000);

        $report = $runner->run($cases, (int) $pause);

        $failed = fn (array $r, string $glue) => collect($r['checks'])->filter(fn ($c) => ! $c['pass'])
            ->map(fn ($c, $n) => "{$n}: {$c['detail']}")->implode($glue);
        $this->table(['Case', 'Result', 'Why it failed'], array_map(fn ($r) => [
            $r['id'], $r['pass'] ? '✅ pass' : '❌ fail', $failed($r, '; '),
        ], $report['results']));
        $t = $report['totals'];
        $this->info("{$t['passed']}/{$t['cases']} reviews passed with the {$report['model']} model.");

        if (! $this->option('only')) {
            $out = $this->option('out') ?: "{$path}/reports";
            File::ensureDirectoryExists($out);
            File::put("{$out}/{$report['model']}-".now()->format('Ymd-His').'.json', json_encode($report, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE));
            $md = "# Weekly review eval: {$report['model']}\n\n{$t['passed']}/{$t['cases']} reviews passed · {$report['ran_at']}\n\n"
                ."| Case | Result | Failed checks |\n|---|---|---|\n";
            foreach ($report['results'] as $r) {
                $md .= "| {$r['id']} | ".($r['pass'] ? '✅' : '❌').' | '.str_replace('|', '\|', $failed($r, '<br>'))." |\n";
            }
            $md .= "\n## Reviews\n";
            foreach ($report['results'] as $r) {
                $md .= "\n### {$r['id']} ({$r['source']})\n\n{$r['text']}\n";
            }
            File::put("{$out}/latest-{$report['model']}.md", $md);
            $this->line("Report: {$out}/latest-{$report['model']}.md");
        }

        return self::SUCCESS;
    }
}
