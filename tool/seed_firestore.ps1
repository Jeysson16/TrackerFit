param(
  [string]$ApiKey = 'AIzaSyBrjfgHF7sj5CBuxhEvnF-BPhX_f_b5P0E',
  [string]$ProjectId = 'activities-schedules',
  [string]$Email = 'jeysson_s.r@hotmail.com',
  [string]$Password = 'jeysson12345'
)

function ConvertTo-FirestoreValue {
  param([Parameter(ValueFromPipeline = $true)]$Value)

  if ($null -eq $Value) {
    return @{ nullValue = $null }
  }

  if ($Value -is [bool]) {
    return @{ booleanValue = $Value }
  }

  if ($Value -is [int] -or $Value -is [long]) {
    return @{ integerValue = "$Value" }
  }

  if ($Value -is [double] -or $Value -is [float] -or $Value -is [decimal]) {
    return @{ doubleValue = [double]$Value }
  }

  if ($Value -is [string]) {
    return @{ stringValue = $Value }
  }

  if ($Value -is [datetime]) {
    return @{ stringValue = $Value.ToString('o') }
  }

  if ($Value -is [System.Collections.IDictionary]) {
    $fields = @{}
    foreach ($key in $Value.Keys) {
      $fields[$key] = ConvertTo-FirestoreValue $Value[$key]
    }
    return @{
      mapValue = @{
        fields = $fields
      }
    }
  }

  if ($Value -is [System.Collections.IEnumerable] -and -not ($Value -is [string])) {
    $values = @()
    foreach ($item in $Value) {
      $values += ,(ConvertTo-FirestoreValue $item)
    }
    return @{
      arrayValue = @{
        values = $values
      }
    }
  }

  return @{ stringValue = "$Value" }
}

function ConvertTo-FirestoreDocument {
  param([hashtable]$Data)

  $fields = @{}
  foreach ($key in $Data.Keys) {
    $fields[$key] = ConvertTo-FirestoreValue $Data[$key]
  }

  return @{ fields = $fields }
}

function Invoke-FirebaseAuth {
  param(
    [string]$MethodName,
    [hashtable]$Body
  )

  $json = $Body | ConvertTo-Json
  $uri = "https://identitytoolkit.googleapis.com/v1/accounts:${MethodName}?key=$ApiKey"
  return Invoke-RestMethod -Method Post -Uri $uri -ContentType 'application/json' -Body $json
}

function Get-AuthSession {
  try {
    return Invoke-FirebaseAuth -MethodName 'signInWithPassword' -Body @{
      email = $Email
      password = $Password
      returnSecureToken = $true
    }
  } catch {
    $details = $_.ErrorDetails.Message
    if ($details -and $details -match 'INVALID_LOGIN_CREDENTIALS|EMAIL_NOT_FOUND') {
      return Invoke-FirebaseAuth -MethodName 'signUp' -Body @{
        email = $Email
        password = $Password
        returnSecureToken = $true
      }
    }
    throw
  }
}

function Write-FirestoreDocument {
  param(
    [string]$DocumentPath,
    [hashtable]$Data,
    [hashtable]$Headers
  )

  $uri = "https://firestore.googleapis.com/v1/projects/$ProjectId/databases/(default)/documents/$DocumentPath"
  $payload = ConvertTo-FirestoreDocument $Data | ConvertTo-Json -Depth 100
  Invoke-RestMethod -Method Patch -Uri $uri -Headers $Headers -ContentType 'application/json' -Body $payload | Out-Null
}

$session = Get-AuthSession
$uid = $session.localId
$headers = @{ Authorization = "Bearer $($session.idToken)" }
$now = [datetime]::UtcNow.ToString('o')
$today = [datetime]::UtcNow.ToString('yyyy-MM-dd')

$documents = @(
  @{
    path = "users/$uid"
    data = @{
      email = $Email
      display_name = 'Jeysson'
      role = 'owner'
      preferred_language = 'es'
      updated_at = $now
      created_at = $now
    }
  },
  @{
    path = 'catalog_sports/sport_gym'
    data = @{
      id = 'sport_gym'
      name = 'Gimnasio'
      icon_name = 'fitness_center'
      description = 'Fuerza, hipertrofia y transferencia atletica.'
    }
  },
  @{
    path = 'catalog_sports/sport_karate'
    data = @{
      id = 'sport_karate'
      name = 'Karate'
      icon_name = 'sports_martial_arts'
      description = 'Tecnica, velocidad y coordinacion.'
    }
  },
  @{
    path = 'catalog_sports/sport_running'
    data = @{
      id = 'sport_running'
      name = 'Running'
      icon_name = 'directions_run'
      description = 'Base aerobica y resistencia.'
    }
  },
  @{
    path = 'catalog_sports/sport_office'
    data = @{
      id = 'sport_office'
      name = 'Movilidad'
      icon_name = 'self_improvement'
      description = 'Descompresion, postura y recuperacion activa.'
    }
  },
  @{
    path = 'catalog_training_types/type_gym_strength'
    data = @{
      id = 'type_gym_strength'
      sport_id = 'sport_gym'
      name = 'Fuerza base'
      description = 'Patrones basicos pesados y progresion lineal.'
    }
  },
  @{
    path = 'catalog_training_types/type_karate_kihon'
    data = @{
      id = 'type_karate_kihon'
      sport_id = 'sport_karate'
      name = 'Kihon y Kumite'
      description = 'Potencia tecnica y desplazamientos.'
    }
  },
  @{
    path = 'catalog_training_types/type_office_mobility'
    data = @{
      id = 'type_office_mobility'
      sport_id = 'sport_office'
      name = 'Movilidad y postura'
      description = 'Recuperacion activa para trabajo de escritorio.'
    }
  },
  @{
    path = 'catalog_exercises/ex_back_squat'
    data = @{
      id = 'ex_back_squat'
      sport_id = 'sport_gym'
      name = 'Sentadilla trasera'
      primary_muscles = @('muscle_legs', 'muscle_core')
      secondary_muscles = @()
      training_types = @('type_gym_strength')
      description = 'Patron principal de fuerza para tren inferior.'
    }
  },
  @{
    path = 'catalog_exercises/ex_kihon'
    data = @{
      id = 'ex_kihon'
      sport_id = 'sport_karate'
      name = 'Kihon de potencia'
      primary_muscles = @('muscle_mixed')
      secondary_muscles = @()
      training_types = @('type_karate_kihon')
      description = 'Bloque tecnico de potencia y precision.'
    }
  },
  @{
    path = 'catalog_exercises/ex_dead_hang'
    data = @{
      id = 'ex_dead_hang'
      sport_id = 'sport_office'
      name = 'Dead Hang'
      primary_muscles = @('muscle_back')
      secondary_muscles = @()
      training_types = @('type_office_mobility')
      description = 'Descarga de hombro y columna.'
    }
  },
  @{
    path = 'catalog_workout_templates/tpl_hybrid_vbt_karate'
    data = @{
      id = 'tpl_hybrid_vbt_karate'
      name = 'Plan Hibrido: VBT + Karate'
      sport_id = 'sport_gym'
      description = 'Bloque mixto de fuerza, karate y movilidad para transferencia atletica.'
      isSmartGenerated = $false
      days = @(
        @{
          id = 'day_hybrid_lower'
          name = 'Lunes: Fuerza de piernas'
          isRestDay = $false
          training_type_ids = @('type_gym_strength')
          exercise_configs = @(
            @{
              exercise_id = 'ex_back_squat'
              orderIndex = 0
              sets = @(
                @{
                  setOrder = 1
                  target_reps_min = 5
                  target_reps_max = 5
                  rest_seconds = 180
                  is_amrap = $false
                },
                @{
                  setOrder = 2
                  target_reps_min = 5
                  target_reps_max = 5
                  rest_seconds = 180
                  is_amrap = $false
                }
              )
            }
          )
        },
        @{
          id = 'day_hybrid_karate'
          name = 'Miercoles: Karate tecnico'
          isRestDay = $false
          training_type_ids = @('type_karate_kihon')
          exercise_configs = @(
            @{
              exercise_id = 'ex_kihon'
              orderIndex = 0
              sets = @(
                @{
                  setOrder = 1
                  duration_seconds = 1200
                  is_amrap = $false
                }
              )
            }
          )
        },
        @{
          id = 'day_hybrid_mobility'
          name = 'Viernes: Movilidad invisible'
          isRestDay = $false
          training_type_ids = @('type_office_mobility')
          exercise_configs = @(
            @{
              exercise_id = 'ex_dead_hang'
              orderIndex = 0
              sets = @(
                @{
                  setOrder = 1
                  duration_seconds = 45
                  is_amrap = $false
                },
                @{
                  setOrder = 2
                  duration_seconds = 45
                  is_amrap = $false
                }
              )
            }
          )
        }
      )
    }
  },
  @{
    path = 'catalog_meta/training_seed'
    data = @{
      version = '2026_06_initial_catalog_v1'
      updated_at = $now
      sports_count = 4
      training_types_count = 3
      exercises_count = 3
      templates_count = 1
    }
  },
  @{
    path = 'achievements/first_session'
    data = @{
      id = 'first_session'
      name = 'Primer cierre'
      description = 'Completa tu primera sesion registrada en Firebase.'
      icon_path = 'milestone'
      xp_reward = 25
    }
  },
  @{
    path = 'food_products/100000000001'
    data = @{
      barcode = '100000000001'
      product_name = 'Avena con frutos rojos'
      brand = 'TrackerFit'
      serving_size = '100 g'
      calories = 352
      proteins_100g = 15
      carbs_100g = 54
      fats_100g = 8
    }
  },
  @{
    path = 'food_products/100000000002'
    data = @{
      barcode = '100000000002'
      product_name = 'Pollo con arroz'
      brand = 'TrackerFit'
      serving_size = '250 g'
      calories = 430
      proteins_100g = 31
      carbs_100g = 32
      fats_100g = 9
    }
  },
  @{
    path = 'food_products/100000000006'
    data = @{
      barcode = '100000000006'
      product_name = 'Platano pre-entreno'
      brand = 'TrackerFit'
      serving_size = '120 g'
      calories = 105
      proteins_100g = 1
      carbs_100g = 27
      fats_100g = 0
    }
  },
  @{
    path = "meal_logs/${uid}_breakfast_seed"
    data = @{
      id = "${uid}_breakfast_seed"
      user_id = $uid
      date = $today
      meal_type = 'breakfast'
      food_product_barcode = '100000000001'
      quantity_consumed = 1
      unit = 'serving'
      total_calories = 352
      total_protein = 15
      total_carbs = 54
      total_fat = 8
    }
  },
  @{
    path = "meal_logs/${uid}_lunch_seed"
    data = @{
      id = "${uid}_lunch_seed"
      user_id = $uid
      date = $today
      meal_type = 'lunch'
      food_product_barcode = '100000000002'
      quantity_consumed = 1
      unit = 'plate'
      total_calories = 430
      total_protein = 31
      total_carbs = 32
      total_fat = 9
    }
  },
  @{
    path = "user_streaks/$uid"
    data = @{
      user_id = $uid
      current_streak = 1
      max_streak = 1
      last_activity_date = $now
      freeze_items_available = 0
    }
  }
)

foreach ($doc in $documents) {
  Write-FirestoreDocument -DocumentPath $doc.path -Data $doc.data -Headers $headers
}

$summary = [ordered]@{
  email = $Email
  uid = $uid
  seeded_documents = $documents.Count
  verified_paths = @(
    "users/$uid",
    'catalog_sports/sport_gym',
    'catalog_workout_templates/tpl_hybrid_vbt_karate',
    "meal_logs/${uid}_breakfast_seed",
    "user_streaks/$uid"
  )
}

$summary | ConvertTo-Json -Depth 6
