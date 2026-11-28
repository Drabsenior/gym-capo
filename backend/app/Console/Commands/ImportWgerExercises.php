<?php

namespace App\Console\Commands;

use App\Models\Exercise;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Http;

/**
 * Copies wger's open exercise library (https://wger.de, CC-BY-SA) into our
 * database. Safe to run again: rows are matched on wger's uuid.
 */
#[Signature('exercises:import-wger')]
#[Description('Import the exercise library from wger.de')]
class ImportWgerExercises extends Command
{
    public const START_URL = 'https://wger.de/api/v2/exerciseinfo/?limit=50&offset=0';

    private const ENGLISH = 2;

    public function handle(): int
    {
        $url = self::START_URL;
        $imported = $skipped = 0;

        while ($url !== null) {
            $page = Http::acceptJson()
                ->withUserAgent('GymCapo/1.0 (exercise import)')
                // Docker Desktop on macOS often has no working IPv6 route,
                // and connections stall instead of falling back to IPv4.
                ->withOptions(['force_ip_resolve' => 'v4'])
                ->timeout(180) // pages carry every translation, so they are big
                ->retry(3, 1000)
                ->get($url)
                ->throw()
                ->json();

            foreach ($page['results'] as $item) {
                $this->importOne($item) ? $imported++ : $skipped++;
            }

            $url = $page['next'];
            $this->output->write('.');
        }

        $this->newLine();
        $this->info("Imported {$imported} exercises, skipped {$skipped} without an English name.");

        return self::SUCCESS;
    }

    /** @param  array<string, mixed>  $item */
    private function importOne(array $item): bool
    {
        $english = collect($item['translations'])->firstWhere('language', self::ENGLISH);
        if ($english === null || trim($english['name']) === '') {
            return false;
        }

        $mainImage = collect($item['images'])->firstWhere('is_main', true) ?? ($item['images'][0] ?? null);

        Exercise::updateOrCreate(
            ['wger_uuid' => $item['uuid']],
            [
                'name' => trim($english['name']),
                'category' => $item['category']['name'],
                'primary_muscles' => $this->muscleNames($item['muscles']),
                'secondary_muscles' => $this->muscleNames($item['muscles_secondary']),
                'equipment' => collect($item['equipment'])->pluck('name')->all(),
                'description' => $this->plainText($english['description'] ?? ''),
                'image_url' => $mainImage['image'] ?? null,
                'license' => $item['license']['short_name'] ?? null,
                'license_author' => $english['license_author'] ?: ($item['license_author'] ?? null),
            ],
        );

        return true;
    }

    /**
     * @param  list<array<string, mixed>>  $muscles
     * @return list<string>
     */
    private function muscleNames(array $muscles): array
    {
        // name_en is the everyday name ("Hamstrings"); name is Latin.
        return collect($muscles)->map(fn ($m) => $m['name_en'] ?: $m['name'])->values()->all();
    }

    /** wger descriptions are HTML; the app shows plain text with bullets. */
    private function plainText(string $html): ?string
    {
        $text = str_replace(['<li>', '</li>', '</p>', '<br>', '<br/>', '<br />'], ['• ', "\n", "\n", "\n", "\n", "\n"], $html);
        $text = html_entity_decode(strip_tags($text), ENT_QUOTES | ENT_HTML5);
        $lines = array_filter(array_map('trim', explode("\n", $text)), fn ($l) => $l !== '');

        return $lines === [] ? null : implode("\n", $lines);
    }
}
