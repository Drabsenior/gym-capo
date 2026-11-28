<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

/**
 * Keeps body-progress photos private (Principle 3):
 *
 *  - re-encoded on arrival (ImagePrep), which strips EXIF metadata such as
 *    the GPS location the phone may have stamped on it, and caps the size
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

    public function __construct(private readonly ImagePrep $prep) {}

    /** @return array{path: string, width: int, height: int} */
    public function put(User $user, UploadedFile $file): array
    {
        ['jpeg' => $jpeg, 'width' => $w, 'height' => $h] = $this->prep->jpeg($file->getContent(), self::MAX_SIDE, self::QUALITY);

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
