//==============================================================================
// Darkest Hour: Europe '44-'45
// Darklight Games (c) 2008-2019
//==============================================================================

class DHIncendiarySubProjectile extends DHProjectile;

var     class<Actor>    FlameEffect;
var private Actor       FlameInstance;

// v4 consolidation variables
var float FlameEffectScale;           // scale multiplier for visual effect
var int   ConsolidationLevel;         // how many patches this one has absorbed (1=small, 2-3=medium, 4-6=large)
var float ConsolidationRadius;        // distance to check for other patches to absorb
var bool  bHasConsolidated;          // prevents multiple consolidation attempts
var int   MaxConsolidationLevel;     // maximum level a patch can reach (6)
var float ConsolidationDelay;        // time to wait before consolidating
var array<DHIncendiarySubProjectile> AbsorbedPatches; // references to patches we've consumed

//==============================================================================
// Variables from deprecated ROThrowableExplosiveProjectile:

var     byte            ThrowerTeam;      // the team number of the person that threw this projectile
var     AvoidMarker     Fear;             // scares the bots away from this

var     int             BurnTicksRemaining; // ticks of burn damage left to apply
var     bool            bTimerActive; 

simulated function PostBeginPlay()
{
    local vector RandomOffset;
    
    super.PostBeginPlay();

    if (Role == ROLE_Authority)
    {
        BurnTicksRemaining = 30;
        
        // increased random positioning to spread patches out more
        RandomOffset.X = (FRand() - 0.5) * 100.0; // ±50 UU random spread (was ±30)
        RandomOffset.Y = (FRand() - 0.5) * 100.0;
        RandomOffset.Z = 0; // keep Z the same
        
        SetLocation(Location + RandomOffset);
        
        // longer delay for consolidation to let patches spread out
        SetTimer(ConsolidationDelay, false);
    }

    if (Level.NetMode != NM_DedicatedServer)
    {
        SpawnScaledFlameEffect();
        bDynamicLight = true;
    }
    else
    {
        bDynamicLight = false;
    }

    if (InstigatorController != none)
    {
        ThrowerTeam = InstigatorController.GetTeamNum();
    }
}

// new function to spawn and scale flame effects
simulated function SpawnScaledFlameEffect()
{
    local float VisualScale, CrossMolotovBonus;
    local int CrossMolotovPatches;
    
    FlameInstance = Spawn(FlameEffect);
    FlameInstance.SetBase(self);
    FlameInstance.SetRelativeLocation(vect(0, 0, 0));
    
    if (FlameInstance != none)
    {
        // check if we absorbed any cross molotov patches (indicated by extended burn time)
        if (BurnTicksRemaining > (default.BurnTicksRemaining + (ConsolidationLevel * 4)))
        {
            CrossMolotovBonus = 0.20; // 20% size bonus for cross interactions
            //Log("FIRE_CONSOLIDATION: cross visual bonus applied!");
        }
        else
        {
            CrossMolotovBonus = 0.0;
        }

        // visual scaling with cross bonus
        if (ConsolidationLevel <= 2)
        {
            VisualScale = 1.0 + (ConsolidationLevel * 0.5) + CrossMolotovBonus;
            FlameEffectScale = VisualScale;
            // testing values, original: 0.9, 0.25
        }
        else if (ConsolidationLevel <= 4)
        {
            VisualScale = 2.0 + ((ConsolidationLevel - 2) * 0.75) + CrossMolotovBonus;
            FlameEffectScale = VisualScale;
             // testing values, original: 1.4, 0.3
        }
        else // Level 5-6
        {
            VisualScale = 3.5 + ((ConsolidationLevel - 4) * 1.0) + CrossMolotovBonus;
            FlameEffectScale = VisualScale;
             // testing values, original: 2.0, 0.4
        }
        
        FlameInstance.SetDrawScale(FlameEffectScale);
        
        // light scaling with cross bonus
        LightRadius = default.LightRadius * (0.7 + (FlameEffectScale * 0.3));
        LightBrightness = default.LightBrightness * (0.7 + (FlameEffectScale * 0.3));
        
        if (Emitter(FlameInstance) != none)
        {
            ScaleEmitterEffect(Emitter(FlameInstance));
        }
        
        //Log("FIRE_CONSOLIDATION: scaled flame to" @ FlameEffectScale @ "for level" @ ConsolidationLevel @ "(cross-molotov bonus:" @ CrossMolotovBonus @ ")");
    }
}

// scale emitter particle properties
simulated function ScaleEmitterEffect(Emitter EmitterActor)
{
    local int i;
    local float ScaleMultiplier, IntensityMultiplier;
    
    ScaleMultiplier = FlameEffectScale;
    
    // extra intensity boost for medium and large patches
    if (ConsolidationLevel >= 3)
    {
        IntensityMultiplier = ScaleMultiplier * 1.2; // 20% extra intensity for medium+
    }
    else
    {
        IntensityMultiplier = ScaleMultiplier;
    }
    
    for (i = 0; i < EmitterActor.Emitters.Length; i++)
    {
        if (EmitterActor.Emitters[i] != none)
        {
            // scale particle size
            EmitterActor.Emitters[i].StartSizeRange.X.Min *= ScaleMultiplier;
            EmitterActor.Emitters[i].StartSizeRange.X.Max *= ScaleMultiplier;
            EmitterActor.Emitters[i].StartSizeRange.Y.Min *= ScaleMultiplier;
            EmitterActor.Emitters[i].StartSizeRange.Y.Max *= ScaleMultiplier;
            
            //  particle count for intensity (especially for medium/large)
            EmitterActor.Emitters[i].ParticlesPerSecond *= IntensityMultiplier;
            EmitterActor.Emitters[i].InitialParticlesPerSecond *= IntensityMultiplier;
            
            // scale velocity for more dramatic effect
            EmitterActor.Emitters[i].StartVelocityRange.Z.Min *= ScaleMultiplier;
            EmitterActor.Emitters[i].StartVelocityRange.Z.Max *= ScaleMultiplier;
            
            // scale X/Y velocity slightly for wider spread on larger patches
            if (ConsolidationLevel >= 3)
            {
                EmitterActor.Emitters[i].StartVelocityRange.X.Min *= (ScaleMultiplier * 0.8);
                EmitterActor.Emitters[i].StartVelocityRange.X.Max *= (ScaleMultiplier * 0.8);
                EmitterActor.Emitters[i].StartVelocityRange.Y.Min *= (ScaleMultiplier * 0.8);
                EmitterActor.Emitters[i].StartVelocityRange.Y.Max *= (ScaleMultiplier * 0.8);
            }
        }
    }
}

simulated function Destroyed()
{
    // clear timer befor cleanup
    SetTimer(0, false);
    
    if (Fear != none) Fear.Destroy();
    if (FlameInstance != none) FlameInstance.Destroy();

    super.Destroyed();
}

// Modified to handle new collision mesh actor - if we hit a col mesh, we switch hit actor to col mesh's owner & proceed as if we'd hit that actor
// Also to call CheckVehicleOccupantsRadiusDamage() instead of DriverRadiusDamage() on a hit vehicle, to properly handle blast damage to any exposed vehicle occupants
// And to fix problem affecting many vehicles with hull mesh modelled with origin on the ground, where even a slight ground bump could block all blast damage
// Also to update Instigator, so HurtRadius attributes damage to the player's current pawn
function HurtRadius(float DamageAmount, float DamageRadius, class<DamageType> DamageType, float Momentum, Vector HitLocation)
{
    local Actor         Victim, TraceActor;
    local DHVehicle     VictimVehicle;
    local ROVehicle     lastTouchedVehicle;
    local ROPawn        VictimPawn;
    local array<ROPawn> checkedROPawns;
    local bool          bAlreadyChecked;
    local vector        VictimLocation, Direction, TraceHitLocation, TraceHitNormal;
    local float         DamageScale, Distance, DamageExposure;
    local int           i;

    // Make sure nothing else runs HurtRadius while we are in the middle of the function
    if (bHurtEntry)
    {
        return;
    }

    UpdateInstigator();

    // Just return if the player switches teams after throwing the explosive - this prevent people TK exploiting by switching teams
    if (InstigatorController == none || InstigatorController.GetTeamNum() != ThrowerTeam || ThrowerTeam == 255)
    {
        return;
    }

    bHurtEntry = true;

    // Find all colliding actors within blast radius, which the blast should damage
    // No longer use VisibleCollidingActors as much slower (FastTrace on every actor found), but we can filter actors & then we do our own, more accurate trace anyway
    foreach CollidingActors(class'Actor', Victim, DamageRadius, HitLocation)
    {
        if (!Victim.bBlockActors || Victim.IsA(class'Projectile'.Name)) // ignore other projectiles
        {
            continue;
        }

        // If hit a collision mesh actor, switch to its owner
        if (Victim.IsA(class'DHCollisionMeshActor'.Name))
        {
            if (DHCollisionMeshActor(Victim).bWontStopBlastDamage)
            {
                continue; // ignore col mesh actor if it is set not to stop blast damage
            }

            Victim = Victim.Owner;
        }

        // Don't damage this projectile, an actor already damaged by projectile impact (HurtWall), cannon actors, non-authority actors, or fluids
        // We skip damage on cannons because the blast will hit the vehicle base so we don't want to double up on damage to the same vehicle
        if (Victim == none ||
            Victim == self ||
            Victim == HurtWall ||
            Victim.IsA(class'DHVehicleCannon'.Name) ||
            Victim.Role < ROLE_Authority ||
            Victim.IsA(class'FluidSurfaceInfo'.Name))
        {
            continue;
        }

        // Now we need to check whether there's something in the way that could shield this actor from the blast
        // Usually we trace to actor's location, but for a vehicle with a cannon we adjust Z location to give a more consistent, realistic tracing height
        // This is because many vehicles are modelled with their origin on the ground, so even a slight bump in the ground could block all blast damage!
        VictimLocation = Victim.Location;
        VictimVehicle = DHVehicle(Victim);

        if (VictimVehicle != none &&
            VictimVehicle.Cannon != none &&
            VictimVehicle.Cannon.AttachmentBone != '')
        {
            VictimLocation.Z = VictimVehicle.GetBoneCoords(VictimVehicle.Cannon.AttachmentBone).Origin.Z;
        }

        // Trace from explosion point to the actor to check whether anything is in the way that could shield it from the blast
        TraceActor = Trace(/*out*/ TraceHitLocation,
                           /*out*/ TraceHitNormal,
                           VictimLocation,
                           HitLocation);

        if (DHCollisionMeshActor(TraceActor) != none)
        {
            if (DHCollisionMeshActor(TraceActor).bWontStopBlastDamage)
            {
                continue;
            }

            TraceActor = TraceActor.Owner; // as normal, if hit a collision mesh actor then switch to its owner
        }

        // Ignore the actor if the blast is blocked by world geometry, a vehicle, or a turret (but don't let a turret block damage to its own vehicle)
        if (TraceActor != none &&
            TraceActor != Victim &&
            (TraceActor.bWorldGeometry ||
             TraceActor.IsA(class'ROVehicle'.Name) ||
             (TraceActor.IsA(class'DHVehicleCannon'.Name) && Victim != TraceActor.Base)))
        {
            continue;
        }

        // Check for hit on player pawn
        VictimPawn = ROPawn(Victim);

        if (VictimPawn != none)
        {
            // If we hit a player pawn, make sure we haven't already registered the hit & add pawn to array of already hit/checked pawns
            for(i = 0; i < checkedROPawns.Length; ++i)
            {
                if (VictimPawn == checkedROPawns[i])
                {
                    bAlreadyChecked = true;
                    break;
                }
            }

            if (bAlreadyChecked)
            {
                bAlreadyChecked = false;
                continue;
            }

            checkedROPawns[checkedROPawns.Length] = VictimPawn;

            // If player is partially shielded from the blast, calculate damage reduction scale
            DamageExposure = VictimPawn.GetExposureTo(HitLocation + 15.0 * -Normal(PhysicsVolume.Gravity));

            if (DamageExposure <= 0.0)
            {
                continue;
            }
        }

        // Calculate damage based on distance from explosion
        Direction = VictimLocation - HitLocation;
        Distance = FMax(1.0, VSize(Direction));
        Direction = Direction / Distance;
        DamageScale = 1.0 - FMax(0.0, (Distance - Victim.CollisionRadius) / DamageRadius);

        if (VictimPawn != none)
        {
            DamageScale *= DamageExposure;
        }

        // Record player responsible for damage caused, & if we're damaging LastTouched actor, reset that to avoid damaging it again at end of function
        if (Instigator == none || Instigator.Controller == none)
        {
            Victim.SetDelayedDamageInstigatorController(InstigatorController);
        }

        if (Victim == LastTouched)
        {
            LastTouched = none;
        }

        // Damage the actor hit by the blast - if it's a vehicle, check for damage to any exposed occupants
        // Log("DamageAmount: "@ DamageScale @", DamageAmount: "@ DamageAmount @", final: "@ (DamageScale*DamageAmount));

        Victim.TakeDamage(DamageScale * DamageAmount,
                          Instigator,
                          VictimLocation - 0.5 * (Victim.CollisionHeight + Victim.CollisionRadius) * Direction,
                          DamageScale * Momentum * Direction,
                          DamageType);

        if (VictimVehicle != none && VictimVehicle.Health > 0)
        {
            CheckVehicleOccupantsRadiusDamage(VictimVehicle,
                                              DamageAmount,
                                              DamageRadius,
                                              DamageType,
                                              Momentum,
                                              HitLocation);
        }
    }

    // Same (or very similar) process for the last actor this projectile hit (Touched), but only happens if actor wasn't found by the check for CollidingActors
    if (LastTouched != none &&
        LastTouched != self &&
        LastTouched.Role == ROLE_Authority &&
        !LastTouched.IsA(class'FluidSurfaceInfo'.Name))
    {
        Direction = LastTouched.Location - HitLocation;
        Distance = FMax(1.0, VSize(Direction));
        Direction = Direction / Distance;
        DamageScale = FMax(LastTouched.CollisionRadius / (LastTouched.CollisionRadius + LastTouched.CollisionHeight),
                           1.0 - FMax(0.0, (Distance - LastTouched.CollisionRadius) / DamageRadius));

        if (Instigator == none || Instigator.Controller == none)
        {
            LastTouched.SetDelayedDamageInstigatorController(InstigatorController);
        }

        LastTouched.TakeDamage(DamageScale * DamageAmount,
                               Instigator,
                               LastTouched.Location - 0.5 * (LastTouched.CollisionHeight + LastTouched.CollisionRadius) * Direction,
                               DamageScale * Momentum * Direction,
                               DamageType);

        lastTouchedVehicle = ROVehicle(LastTouched);

        if (lastTouchedVehicle != none && lastTouchedVehicle.Health > 0)
        {
            CheckVehicleOccupantsRadiusDamage(lastTouchedVehicle,
                                              DamageAmount,
                                              DamageRadius,
                                              DamageType,
                                              Momentum,
                                              HitLocation);
        }

        LastTouched = none;
    }

    bHurtEntry = false;
}

// New function to check for possible blast damage to all vehicle occupants that don't have collision of their own & so won't be 'caught' by HurtRadius
function CheckVehicleOccupantsRadiusDamage(ROVehicle Vehicle, float DamageAmount, float DamageRadius, class<DamageType> DamageType, float Momentum, Vector HitLocation)
{
    local ROVehicleWeaponPawn WeaponPawn;
    local int i, NumWeapons;

    if (Vehicle.Driver != none &&
        Vehicle.DriverPositions[Vehicle.DriverPositionIndex].bExposed &&
        !Vehicle.Driver.bCollideActors &&
        !Vehicle.bRemoteControlled)
    {
        VehicleOccupantBlastDamage(Vehicle.Driver, DamageAmount, DamageRadius, DamageType, Momentum, HitLocation);
    }

    NumWeapons = Vehicle.WeaponPawns.Length;

    for(i = 0; i < NumWeapons; ++i)
    {
        WeaponPawn = ROVehicleWeaponPawn(Vehicle.WeaponPawns[i]);
        if (WeaponPawn != none &&
            WeaponPawn.Driver != none &&
            ((WeaponPawn.bMultiPosition && WeaponPawn.DriverPositions[WeaponPawn.DriverPositionIndex].bExposed) ||
             WeaponPawn.bSinglePositionExposed) &&
            !WeaponPawn.bCollideActors &&
            !WeaponPawn.bRemoteControlled)
        {
            VehicleOccupantBlastDamage(WeaponPawn.Driver, DamageAmount, DamageRadius, DamageType, Momentum, HitLocation);
        }
    }
}

function VehicleOccupantBlastDamage(Pawn Pawn, float DamageAmount, float DamageRadius, class<DamageType> DamageType, float Momentum, Vector HitLocation)
{
    local Actor  TraceHitActor;
    local coords HeadBoneCoords;
    local vector HeadLocation, TraceHitLocation, TraceHitNormal, Direction;
    local float  Dist, DamageScale;

    if (Pawn != none)
    {
        HeadBoneCoords = Pawn.GetBoneCoords(Pawn.HeadBone);
        HeadLocation = HeadBoneCoords.Origin + ((Pawn.HeadHeight + (0.5 * Pawn.HeadRadius)) * Pawn.HeadScale * HeadBoneCoords.XAxis);

        // Trace from the explosion to the top of player pawn's head & if there's a blocking actor in between (probably the vehicle), exit without damaging pawn
        foreach TraceActors(class'Actor', TraceHitActor, TraceHitLocation, TraceHitNormal, HeadLocation, HitLocation)
        {
            if (TraceHitActor.bBlockActors)
                return;
        }

        // Calculate damage based on distance from explosion
        Direction = Pawn.Location - HitLocation;
        Dist = FMax(1.0, VSize(Direction));
        Direction = Direction / Dist;
        DamageScale = 1.0 - FMax(0.0, (Dist - Pawn.CollisionRadius) / DamageRadius);

        // Damage the vehicle occupant
        if (DamageScale > 0.0)
        {
            Pawn.SetDelayedDamageInstigatorController(InstigatorController);
            Pawn.TakeDamage(DamageScale * DamageAmount,
                            InstigatorController.Pawn,
                            Pawn.Location - (0.5 * (Pawn.CollisionHeight + Pawn.CollisionRadius)) * Direction,
                            DamageScale * Momentum * Direction,
                            DamageType);
        }
    }
}

// New function updating Instigator reference to ensure damage is attributed to correct player, as may have switched to different pawn since throwing, e.g. entered vehicle
simulated function UpdateInstigator()
{
    if (InstigatorController != none && InstigatorController.Pawn != none)
    {
        Instigator = InstigatorController.Pawn;
    }
}

simulated function Landed(Vector HitNormal)
{
    local Actor         Victim;
    local DHVehicle     VictimVehicle;

    UpdateInstigator();

    // Just return if the player switches teams after throwing the explosive - this prevent people TK exploiting by switching teams
    if (InstigatorController == none || InstigatorController.GetTeamNum() != ThrowerTeam || ThrowerTeam == 255)
    {
        return;
    }

    // Set vehicles on fire!
    foreach CollidingActors(class'Actor', Victim, DamageRadius, Location)
    {
        // If hit a collision mesh actor, switch to its owner
        if (Victim.IsA(class'DHCollisionMeshActor'.Name))
        {
            if (DHCollisionMeshActor(Victim).bWontStopBlastDamage)
            {
                continue; // ignore col mesh actor if it is set not to stop blast damage
            }

            Victim = Victim.Owner;
        }

        VictimVehicle = DHVehicle(Victim);

        if (VictimVehicle != none && VictimVehicle.Health > 0)
        {
            VictimVehicle.TakeIncendiaryDamage(Instigator, Location, MyDamageType);
        }
    }
}

simulated function HitWall(Vector HitNormal, Actor Wall)
{
    local RODestroyableStaticMesh DestroyMesh;
    local Class<DamageType> NextDamageType;
    local int i, DamageTypesAmount;
    local float ImpactSpeed, ImpactObliquityAngle, ObliquityDotProduct;

    DestroyMesh = RODestroyableStaticMesh(Wall);
    ImpactSpeed = VSize(Velocity);
    ObliquityDotProduct = Normal(-Velocity) dot HitNormal;
    ImpactObliquityAngle = Acos(ObliquityDotProduct) * 180.0 / Pi;

    // We hit a destroyable mesh that is so weak it doesn't stop bullets (e.g. glass), so we'll probably break it instead of bouncing off it
    if (DestroyMesh != none && DestroyMesh.bWontStopBullets)
    {
        // On a server (single player), we'll simply cause enough damage to break the mesh
        if (Role == ROLE_Authority)
        {
            DestroyMesh.TakeDamage(DestroyMesh.Health + 1,
                                  Instigator,
                                  Location,
                                  MomentumTransfer * Normal(Velocity),
                                  class'DHWeaponBashDamageType');

            // But it will only take damage if it's vulnerable to a weapon bash - so check if it's been reduced to zero Health & if so then we'll exit without deflecting
            if (DestroyMesh.Health < 0)
            {
                return;
            }
        }
        // Problem is that a client needs to know right now whether or not the mesh will break, so it can decide whether or not to bounce off
        // So as a workaround we'll loop through the meshes TypesCanDamage array & check if the server's weapon bash DamageType will have broken the mesh
        else
        {
            DamageTypesAmount = DestroyMesh.TypesCanDamage.Length;
            for(i = 0; i < DamageTypesAmount; ++i)
            {
                // The destroyable mesh will be damaged by a weapon bash, so we'll exit without deflecting
                NextDamageType = DestroyMesh.TypesCanDamage[i];
                if (NextDamageType == class'DHWeaponBashDamageType' ||
                    ClassIsChildOf(class'DHWeaponBashDamageType', NextDamageType))
                {
                    return;
                }
            }
        }
    }
}

// Modified to handle new collision mesh actor - if we hit a CM we switch hit actor to CM's owner & proceed as if we'd hit that actor
simulated singular function Touch(Actor Other)
{
    local vector hitLocation, hitNormal;

    // Added splash if projectile hits a fluid surface
    if (FluidSurfaceInfo(Other) != none)
    {
        self.Destroy();
    }

    if (Other == none || (!Other.bProjTarget && !Other.bBlockActors))
    {
        return;
    }

    // We use TraceThisActor do a simple line check against the actor we've hit, to get an accurate HitLocation to pass to ProcessTouch()
    // It's more accurate than using our current location as projectile has often travelled further by the time this event gets called
    // But if that trace returns true then it somehow didn't hit the actor, so we fall back to using our current location as the HitLocation
    // Also skip trace & use our location if velocity is zero (touching actor when projectile spawns) or hit a Mover actor (legacy, don't know why)
    if (VSizeSquared(Velocity) == 0 ||
        Other.IsA(class'Mover'.Name) ||
        Other.TraceThisActor(/*out*/ hitLocation,
                             /*out*/ hitNormal,
                             Location,
                             Location - (2.0 * Velocity),
                             GetCollisionExtent()))
    {
        hitLocation = Location;
    }

    // Special handling for hit on a collision mesh actor - switch hit actor to CM's owner & proceed as if we'd hit that actor
    if (Other.IsA(class'DHCollisionMeshActor'.Name))
    {
        if (DHCollisionMeshActor(Other).bWontStopThrownProjectile)
        {
            return; // exit, doing nothing, if col mesh actor is set not to stop a thrown projectile, e.g. grenade or satchel
        }

        Other = Other.Owner;
    }

    // Now call ProcessTouch(), which is the where the class-specific Touch functionality gets handled
    // Record LastTouched to make sure that if HurtRadius gets called to give blast damage, it will always 'find' the hit actor
    LastTouched = Other;
    ProcessTouch(Other, hitLocation);
    LastTouched = none;
}

simulated function ProcessTouch(Actor Other, Vector HitLocation)
{
    local vector tempHitLocation, hitNormal;

    if (Other == Instigator ||
        Other.Base == Instigator ||
        ROBulletWhipAttachment(Other) != none)
    {
        return;
    }

    Trace(/*out*/ tempHitLocation,
          /*out*/ hitNormal,
          HitLocation + Normal(Velocity) * 50.0,
          HitLocation - Normal(Velocity) * 50.0,
          true); // get a reliable HitNormal for a deflection

    // call HitWall for all hit actors, so grenades etc bounce off things like turrets or other players
    HitWall(hitNormal, Other);
}


function Timer()
{
    local Pawn Victim;
    local float DamageScale, PatchDamage, PatchBurnDamage;
    local float BurnDuration, DamageMultiplier;
    // victim count for logging purposes
    local int VictimCount;
    // first call for consolidation
    if (!bHasConsolidated)
    {
        ConsolidateNearbyPatches();
        return;
    }

    if (bTimerActive)
    {
        return;
    }
    
    bTimerActive = true;

    if (BurnTicksRemaining <= 0)
    {
        Destroy();
        return;
    }

    //
    PatchDamage = Damage; // this may now be scaled up from consolidation
    VictimCount = 0;
    
    // damage application logic
    foreach CollidingActors(class'Pawn', Victim, DamageRadius, Location)
    {
        VictimCount++;
        
        DamageScale = 1.0 - FMax(0.0, (VSize(Victim.Location - Location) - Victim.CollisionRadius) / DamageRadius);
        
        DamageMultiplier = 1.0;
        if (DHPawn(Victim) != none)
        {
            if ((Level.TimeSeconds - DHPawn(Victim).LastFirePatchDamageTime) < DHPawn(Victim).FirePatchDamageReduction)
            {
                DamageMultiplier = DHPawn(Victim).FirePatchDamageMultiplier;
                //Log("FIRE_PATCH: Victim" @ Victim @ "has recent fire damage, applying" @ (DamageMultiplier * 100) @ "% damage");
            }
            else
            {
                DHPawn(Victim).LastFirePatchDamageTime = Level.TimeSeconds;
                //Log("FIRE_PATCH: Victim" @ Victim @ "taking full fire damage, timer reset");
            }
        }

        PatchBurnDamage = PatchDamage * DamageScale * DamageMultiplier;

        // add consolidation level to logging
        //Log("FIRE_PATCH_DAMAGE: level" @ ConsolidationLevel @ "Victim:" @ Victim @ "BaseDamage:" @ PatchDamage @ "DamageScale:" @ DamageScale @ "DamageMultiplier:" @ DamageMultiplier @ "FinalDamage:" @ PatchBurnDamage);

        Victim.TakeDamage(PatchBurnDamage, Instigator, Victim.Location, vect(0,0,0), class'DHMolotovFirePatchDamageType');

        //Log("FIRE_PATCH_APPLIED: TakeDamage called on" @ Victim @ "for" @ PatchBurnDamage @ "damage");

        // ignition logic with slight modification for consolidation level
        if (DHPawn(Victim) != none && !DHPawn(Victim).bMolotovOnFire && !DHPawn(Victim).bOnFire && 
            FRand() < (0.15 + (ConsolidationLevel * 0.01))) // slightly higher chance for consolidated patches
        {
            BurnDuration = 4.0 + FRand()*2.0;
            DHPawn(Victim).IgniteFromMolotov(InstigatorController, BurnDuration, PatchBurnDamage);
        }
    }

    BurnTicksRemaining--;
    
    if (BurnTicksRemaining > 0)
    {
        SetTimer(1.0, false);
    }
    else
    {
        Destroy();
    }
    
    bTimerActive = false;
}

// Modified to fix UT2004 bug affecting non-owning net players in any vehicle with bPCRelativeFPRotation (nearly all), often causing effects to be skipped
// Vehicle's rotation was not being factored into calcs using the PlayerController's rotation, which effectively randomised the result of this function
simulated function bool EffectIsRelevant(Vector SpawnLocation, bool bForceDedicated)
{
    local PlayerController PlayerController;

    // Only relevant on a dedicated server if the bForceDedicated option has been passed
    if (Level.NetMode == NM_DedicatedServer)
    {
        return bForceDedicated;
    }

    if (Role < ROLE_Authority)
    {
        // Always relevant for the owning net player, i.e. the player that fired the projectile
        if (Instigator != none && Instigator.IsHumanControlled())
        {
            return true;
        }

        // Not relevant to other net clients if the projectile has not been drawn on their screen recently (within last 3 seconds)
        if ((Level.TimeSeconds-LastRenderTime) >= 3.0)
        {
            return false;
        }
    }

    PlayerController = Level.GetLocalPlayerController();

    if (PlayerController == none || PlayerController.ViewTarget == none)
    {
        return false;
    }

    // Check to see whether effect would spawn off to the side or behind where player is facing, & if so then only spawn if within quite close distance
    // Using PC's CalcViewRotation, which is the last recorded camera rotation, so a simple way of getting player's non-relative view rotation, even in vehicles
    // (doesn't apply to the player that fired the projectile)
    if (PlayerController.Pawn != Instigator &&
        vector(PlayerController.CalcViewRotation) dot (SpawnLocation-PlayerController.ViewTarget.Location) < 0.0)
    {
        return VSizeSquared(PlayerController.ViewTarget.Location-SpawnLocation) < (1600*1600); // 1600 UU or 26.5m (changed to VSizeSquared as more efficient)
    }

    // Effect relevance is based on normal distance check
    return CheckMaxEffectDistance(PlayerController, SpawnLocation);
}

simulated function PhysicsVolumeChange(PhysicsVolume NewVolume)
{
    // if thrown projectile hits water
    if (NewVolume != none && NewVolume.bWaterVolume)
    {
        // fire is out!
        self.Destroy();
    }
}

// main consolidation function called by first timer
function ConsolidateNearbyPatches()
{
    local DHIncendiarySubProjectile NearbyPatch;
    local array<DHIncendiarySubProjectile> PatchesToAbsorb;
    local array<DHIncendiarySubProjectile> SmallPatches, MediumPatches;
    local float Distance;
    local int i, TotalAbsorbed, MaxAbsorptions;

    if (bHasConsolidated)
    {
        return;
    }
    
    bHasConsolidated = true;

    //Log("FIRE_CONSOLIDATION: starting consolidation check for patch at" @ Location @ "ConsolidationLevel:" @ ConsolidationLevel);

    // check if we've reached maximum consolidation level
    if (ConsolidationLevel >= MaxConsolidationLevel)
    {
        //Log("FIRE_CONSOLIDATION: patch already at maximum level" @ MaxConsolidationLevel @ ", skipping consolidation");
        SetTimer(1.0, false);
        return;
    }

    // find ALL nearby fire patches from ANY molotov (not just same explosion)
    foreach RadiusActors(class'DHIncendiarySubProjectile', NearbyPatch, ConsolidationRadius, Location)
    {
        if (NearbyPatch != self && 
            !NearbyPatch.bHasConsolidated && 
            NearbyPatch.BurnTicksRemaining > 0)
        {
            Distance = VSize(NearbyPatch.Location - Location);
            
            // only absorb patches that are very close
            if (Distance < ConsolidationRadius * 0.7)
            {
                // check if this is a cross molotov interaction
                if (NearbyPatch.Instigator != self.Instigator || 
                    Abs(NearbyPatch.BurnTicksRemaining - self.BurnTicksRemaining) > 5)
                {
                    //Log("FIRE_CONSOLIDATION: found cross patch - Level" @ NearbyPatch.ConsolidationLevel @ "at distance" @ Distance);
                }
                else
                {
                    //Log("FIRE_CONSOLIDATION: found own molotov patch - Level" @ NearbyPatch.ConsolidationLevel @ "at distance" @ Distance);
                }

                // categorize patches by size for selection
                if (NearbyPatch.ConsolidationLevel == 1)
                {
                    SmallPatches[SmallPatches.Length] = NearbyPatch;
                }
                else if (NearbyPatch.ConsolidationLevel <= 3)
                {
                    MediumPatches[MediumPatches.Length] = NearbyPatch;
                }
                // don't absorb large patches (Level 4+), let them stay independent
            }
        }
    }

    // 
    MaxAbsorptions = GetMaxAbsorptionsForLevel(ConsolidationLevel);
    TotalAbsorbed = 0;
    
    // smart absorption priority
    for (i = 0; i < SmallPatches.Length && TotalAbsorbed < MaxAbsorptions; i++)
    {
        if (SmallPatches[i] != none && SmallPatches[i].BurnTicksRemaining > 0)
        {
            PatchesToAbsorb[PatchesToAbsorb.Length] = SmallPatches[i];
            TotalAbsorbed++;
        }
    }
    
    if (ConsolidationLevel >= 3)
    {
        for (i = 0; i < MediumPatches.Length && TotalAbsorbed < MaxAbsorptions; i++)
        {
            if (MediumPatches[i] != none && MediumPatches[i].BurnTicksRemaining > 0)
            {
                PatchesToAbsorb[PatchesToAbsorb.Length] = MediumPatches[i];
                TotalAbsorbed++;
            }
        }
    }

    // process absorptions with enhanced cross molotov handling
    for (i = 0; i < PatchesToAbsorb.Length; i++)
    {
        if (PatchesToAbsorb[i] != none)
        {
            AbsorbFirePatchEnhanced(PatchesToAbsorb[i]);
        }
    }

    if (TotalAbsorbed > 0)
    {
        ConsolidationLevel = FMin(ConsolidationLevel + TotalAbsorbed, MaxConsolidationLevel);
        
        // enhanced damage scaling for cross molotov interactions
        Damage = default.Damage * (0.9 + (ConsolidationLevel * 0.1));
        DamageRadius = default.DamageRadius * (0.95 + (ConsolidationLevel * 0.05));
        
        // cross molotov bonus: extend burn time more when absorbing older patches
        BurnTicksRemaining = default.BurnTicksRemaining + (TotalAbsorbed * 4); // increased from 3
        
       //Log("FIRE_CONSOLIDATION: Absorbed" @ TotalAbsorbed @ "patches (including cross molotov). New level:" @ ConsolidationLevel);
        
        if (Level.NetMode != NM_DedicatedServer)
        {
            if (FlameInstance != none)
            {
                FlameInstance.Destroy();
            }
            SpawnScaledFlameEffect();
        }
    }

    SetTimer(1.0, false);
}

// helper function to determine absorption limits per level
function int GetMaxAbsorptionsForLevel(int CurrentLevel)
{
    switch (CurrentLevel)
    {
        case 1: // small patches can absorb 1-2 patches to become medium
            return 2;
        case 2: // small to medium can absorb 1-3 more
            return 3; // increased from 2
        case 3: // medium patches can absorb 1-2 patches to become large
            return 2;
        case 4: // medium to large can absorb 1-2 more 
            return 2;
        case 5: // large patches can absorb 1 more to become max
            return 1;
        default: // level 6+ can't absorb anymore
            return 0;
    }
}

// enhanced absorption function that handles cross molotov interactions
function AbsorbFirePatchEnhanced(DHIncendiarySubProjectile OtherPatch)
{
    local bool bCrossMolotovInteraction;
    local float BurnTimeBonus;
    local string InteractionType;

    if (OtherPatch != none)
    {
        // detect cross molotov interaction
        bCrossMolotovInteraction = (OtherPatch.Instigator != self.Instigator) || 
                                  (Abs(OtherPatch.BurnTicksRemaining - self.BurnTicksRemaining) > 5);

        // mark absorbed patch
        OtherPatch.bHasConsolidated = true;
        AbsorbedPatches[AbsorbedPatches.Length] = OtherPatch;
        
        // enhanced burn time calculation for cross-molotov interactions
        if (bCrossMolotovInteraction)
        {
            BurnTimeBonus = OtherPatch.BurnTicksRemaining * 0.75; // 75% of remaining time for cross molotov
            InteractionType = "CROSS-MOLOTOV";
            //Log("FIRE_CONSOLIDATION: cross absorption. bonus burn time:" @ BurnTimeBonus);
        }
        else
        {
            BurnTimeBonus = OtherPatch.BurnTicksRemaining * 0.5; // 50% for same-molotov
            InteractionType = "same-molotov";
        }
        
        BurnTicksRemaining += BurnTimeBonus;
        
        // 
        //Log("FIRE_CONSOLIDATION: absorbing" @ InteractionType @ "patch with" @ OtherPatch.BurnTicksRemaining @ "ticks remaining, bonus:" @ BurnTimeBonus);
        
        OtherPatch.Destroy();
    }
}

defaultproperties
{
    bNetTemporary=false
    bBlockHitPointTraces=false
    LifeSpan=30.0

    // damage and radius
    Damage=25.0
    DamageRadius=100.0
    MyDamageType=class'DHMolotovFirePatchDamageType'

    // physics
    Physics=PHYS_Falling
    bCollideWorld=true
    bCollideActors=true
    bBlockActors=false
    CollisionRadius=5.0
    CollisionHeight=0.0
    bBounce=false
    MaxSpeed=1500.0

    // fx
    FlameEffect=class'DH_Effects.DHMolotovCoctailProjectile'

    // sound
    SoundVolume=80;
    SoundRadius=500
    AmbientSound=Sound'DH_MolotovCocktail.burning-loop'//Sound'Amb_Destruction.Fire.Krasnyi_Fire_House02'//Sound'Amb_Destruction.Fire.Kessel_Fire_Small_Barrel'

    // give light
    // LightType=LT_Pulse
    // LightBrightness=3.0
    // LightRadius=70.0
    // LightHue=10
    // LightSaturation=255

    FlameEffectScale=1.0
    ConsolidationLevel=1
    ConsolidationRadius=50.0        // increased from 45.0 to allow slightly more consolidation
    MaxConsolidationLevel=6         // how many patches to be absorbed max
    ConsolidationDelay=0.75
    bHasConsolidated=false
}
