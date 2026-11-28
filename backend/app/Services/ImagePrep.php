<?php

namespace App\Services;

use RuntimeException;

/**
 * Turns any uploaded photo into a plain JPEG of a capped size.
 *
 * Re-encoding draws the pixels into a fresh file, so nothing else the phone
 * stamped on the original survives: EXIF data such as the GPS location,
 * the camera serial, the time it was taken.
 */
class ImagePrep
{
    /** @return array{jpeg: string, width: int, height: int} */
    public function jpeg(string $bytes, int $maxSide, int $quality = 85): array
    {
        $image = @imagecreatefromstring($bytes);
        if ($image === false) {
            throw new RuntimeException('Not an image we can read.');
        }

        [$w, $h] = [imagesx($image), imagesy($image)];
        $scale = min(1, $maxSide / max($w, $h));
        if ($scale < 1) {
            $image = imagescale($image, (int) round($w * $scale), (int) round($h * $scale));
            [$w, $h] = [imagesx($image), imagesy($image)];
        }

        ob_start();
        imagejpeg($image, null, $quality);

        return ['jpeg' => (string) ob_get_clean(), 'width' => $w, 'height' => $h];
    }
}
