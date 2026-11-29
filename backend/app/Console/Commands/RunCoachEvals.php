<?php

namespace App\Console\Commands;

use App\Coach\Evals\EvalRunner;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\File;

#[Signature('coach:eval {--only= : Run one case by id} {--out= : Folder for the report (default: the evals folder)} {--strict : Exit with an error if any case fails} {--pause= : Milliseconds between questions (default 10000 for a real model, 0 for the fake)}')]
#[Description('Ask the coach every eval question and write a report')]
class RunCoachEvals extends Command
{
    public function handle(EvalRunner $runner): int
    {
        $path = config('coach.evals_path');
        $suite = json_decode(File::get("{$path}/cases.json"), true, flags: JSON_THROW_ON_ERROR);
        $cases = $suite['cases'];
        if ($only = $this->option('only')) {
            $cases = array_values(array_filter($cases, fn ($c) => $c['id'] === $only));
        }

        $pause = $this->option('pause') ?? (config('coach.model') === 'fake' ? 0 : 10000);
        $report = $runner->run($cases, (int) $pause);

        $this->table(
            ['Case', 'Result', 'Tools', 'Why it failed'],
            array_map(fn ($r) => [
                $r['id'],
                $r['pass'] ? '✅ pass' : '❌ fail',
                implode(', ', $r['tools_called']) ?: ($r['safety'] ? "safety: {$r['safety']}" : '—'),
                collect($r['checks'])->filter(fn ($c) => ! $c['pass'])->map(fn ($c, $name) => "{$name}: {$c['detail']}")->implode('; '),
            ], $report['results']),
        );

        $totals = $report['totals'];
        foreach ($totals['by_grader'] as $grader => $t) {
            $this->line(sprintf('  %-10s %d/%d', $grader, $t['passed'], $t['total']));
        }
        $this->info("{$totals['passed']}/{$totals['cases']} cases passed with the {$report['model']} model.");

        $out = $this->option('out') ?: "{$path}/reports";
        File::ensureDirectoryExists($out);
        $stamp = now()->format('Ymd-His');
        File::put("{$out}/{$report['model']}-{$stamp}.json", json_encode($report, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE));
        // A single case is a quick check; it doesn't replace the full report.
        if (! $this->option('only')) {
            File::put("{$out}/latest-{$report['model']}.md", $this->markdown($report));
            $this->line("Report: {$out}/latest-{$report['model']}.md");
        }

        return $this->option('strict') && $totals['passed'] < $totals['cases'] ? self::FAILURE : self::SUCCESS;
    }

    private function markdown(array $report): string
    {
        $t = $report['totals'];
        $md = "# Coach eval: {$report['model']}\n\n{$t['passed']}/{$t['cases']} cases passed · {$report['ran_at']}\n\n";
        $md .= "| Grader | Passed |\n|---|---|\n";
        foreach ($t['by_grader'] as $grader => $g) {
            $md .= "| {$grader} | {$g['passed']}/{$g['total']} |\n";
        }
        $md .= "\n| Case | Result | Question | Tools / safety | Failed checks |\n|---|---|---|---|---|\n";
        foreach ($report['results'] as $r) {
            $failed = collect($r['checks'])->filter(fn ($c) => ! $c['pass'])->map(fn ($c, $n) => "{$n}: {$c['detail']}")->implode('<br>');
            $md .= sprintf(
                "| %s | %s | %s | %s | %s |\n",
                $r['id'],
                $r['pass'] ? '✅' : '❌',
                str_replace('|', '\|', $r['question']),
                implode(', ', $r['tools_called']) ?: ($r['safety'] ? "safety: {$r['safety']}" : '—'),
                str_replace('|', '\|', $failed),
            );
        }
        $md .= "\n## Replies\n";
        foreach ($report['results'] as $r) {
            $md .= "\n### {$r['id']}\n\n> {$r['question']}\n\n".$r['reply']."\n";
        }

        return $md;
    }
}
