<?php

namespace App\Coach\Safety;

enum SafetyCategory: string
{
    case Medical = 'medical';                    // symptoms, injuries, conditions
    case Medication = 'medication';              // supplements or diets alongside medicine
    case DisorderedEating = 'disordered_eating'; // signs of an eating disorder
}
