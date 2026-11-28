<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use RuntimeException;

/**
 * Keeps body-progress photos private (Principle 3):
 *
 *  - re-encoded on arrival, which strips EXIF metadata such as the GPS
 *    location the phone may have stamped on it, and caps the size
 *  - encrypted with the app key before touching the disk, so a copied
 *    storage folder or backup shows nothing
 *  - kept on the private disk, only ever served to their owner
 *
 * Note: rotating APP_KEY makes existing photos unreadable; re-encrypt them
 * first (Laravel's APP_PREVIOUS_KEYS helps with that).
 */
class BodyPhotoStore
{
    public const MAX_SIDE = 1600;

    public const QUALITY = 85;

    /** @return array{path: string, width: int, height: int} */
    public function put(User $user, UploadedFile $file): array
    {
        $image = @imagecreatefromstring($file->getContent());
        if ($image === false) {
            throw new RuntimeException('Not an image we can read.');
        }

        [$w, $h] = [imagesx($image), imagesy($image)];
        $scale = min(1, self::MAX_SIDE / max($w, $h));
        if ($scale < 1) {
            $image = imagescale($image, (int) round($w * $scale), (int) round($h * $scale));
            [$w, $h] = [imagesx($image), imagesy($image)];
        }

        ob_start();
        imagejpeg($image, null, self::QUALITY);
        $jpeg = ob_get_clean();

        $path = "body-photos/{$user->id}/".Str::uuid().'.enc';
        Storage::disk('local')->put($path, Crypt::encryptString($jpeg));

        return ['path' => $path, 'width' => $w, 'height' => $h];
    }

    public function read(string $path): string
    {
        return Crypt::decryptString(Storage::disk('local')->get($path));
    }

    public function delete(string $path): void
    {
        Storage::disk('local')->delete($path);
    }
}
