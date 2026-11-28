<?php

namespace Tests\Feature;

use App\Models\BodyPhoto;
use App\Models\User;
use App\Models\WeighIn;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\Storage;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class BodyPhotoTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo('2026-11-28 12:00:00');
        Storage::fake('local');
        $this->user = User::factory()->create();
        Sanctum::actingAs($this->user);
    }

    private function upload(array $data = []): TestResponse
    {
        return $this->post('/api/body-photos', [
            'photo' => UploadedFile::fake()->image('me.jpg', 2400, 3200),
            'pose' => 'front',
            'taken_on' => '2026-11-28',
            ...$data,
        ], ['Accept' => 'application/json']);
    }

    public function test_photos_are_shrunk_and_encrypted_on_disk(): void
    {
        $photo = BodyPhoto::find($this->upload()->assertCreated()->json('data.id'));

        $this->assertSame([1200, 1600], [$photo->width, $photo->height]); // longest side 1,600
        $onDisk = Storage::disk('local')->get($photo->path);
        $this->assertStringStartsNotWith("\xFF\xD8", $onDisk); // not a readable JPEG…
        $this->assertStringStartsWith("\xFF\xD8", Crypt::decryptString($onDisk)); // …until decrypted

        $image = $this->get("/api/body-photos/{$photo->id}/image")->assertOk();
        $this->assertSame('image/jpeg', $image->headers->get('Content-Type'));
        $this->assertStringContainsString('private', $image->headers->get('Cache-Control'));
        $this->assertStringStartsWith("\xFF\xD8", $image->getContent());
    }

    public function test_the_list_pairs_each_photo_with_that_days_weight(): void
    {
        WeighIn::factory()->for($this->user)->create(['date' => '2026-11-01', 'weight_kg' => 84]);
        WeighIn::factory()->for($this->user)->create(['date' => '2026-11-27', 'weight_kg' => 81.5]);
        $this->upload(['taken_on' => '2026-11-02', 'pose' => 'side']);
        $this->upload();

        $this->getJson('/api/body-photos')
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.taken_on', '2026-11-28')
            ->assertJsonPath('data.0.weight_kg', 81.5)
            ->assertJsonPath('data.1.pose', 'side')
            ->assertJsonPath('data.1.weight_kg', 84);
    }

    public function test_photos_are_private_and_deletable(): void
    {
        $photo = BodyPhoto::find($this->upload()->json('data.id'));

        Sanctum::actingAs(User::factory()->create());
        $this->get("/api/body-photos/{$photo->id}/image", ['Accept' => 'application/json'])->assertNotFound();
        $this->deleteJson("/api/body-photos/{$photo->id}")->assertNotFound();

        Sanctum::actingAs($this->user);
        $this->deleteJson("/api/body-photos/{$photo->id}")->assertNoContent();
        Storage::disk('local')->assertMissing($photo->path);
    }

    public function test_bad_uploads_are_refused(): void
    {
        $this->upload(['photo' => UploadedFile::fake()->create('notes.pdf', 10, 'application/pdf')])->assertJsonValidationErrors('photo');
        $this->upload(['pose' => 'handstand'])->assertJsonValidationErrors('pose');
        $this->upload(['taken_on' => '2026-12-01'])->assertJsonValidationErrors('taken_on');
    }
}
