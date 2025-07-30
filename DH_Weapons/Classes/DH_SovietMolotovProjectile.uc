//==============================================================================
// Darkest Hour: Europe '44-'45
// Darklight Games (c) 2008-2019
//==============================================================================

class DH_SovietMolotovProjectile extends DHThrowableIncendiaryProjectile;


/* 
testing v2 new molotov functionality.
new molotov to act like a grenade explosion for instant damage application

objectives: 
reduce multiple, simultaneous damage applications from old fire patches
single  explosion for initial damage
apply burn effect to pawns in the explosion radius
burn logic will be created new to unlink from bOnFire
to follow
*/
function Explode(vector HitLocation, vector HitNormal)
{
    local Pawn Victim;
    local float ImpactRadius, ImpactDamage;
    local array<Pawn> IgnitedPawns;
    local int i;

    ImpactRadius = 100.0; // small radius high damage 
    ImpactDamage = 120.0; // initial to be the primary damage of the molotov 

    // grenade-like damage application -az
    foreach RadiusActors(class'Pawn', Victim, ImpactRadius, HitLocation)
    {
        Log("MolotovImpact: Applying " $ string(ImpactDamage) $ " impact damage to " $ Victim);
        Victim.TakeDamage(ImpactDamage, Instigator, HitLocation, vect(0,0,0), class'DHMolotovImpactDamageType');
        // ignition logic here -az
        if (DHPawn(Victim) != none)
        {
            DHPawn(Victim).IgniteFromMolotov(InstigatorController, 6.0); // six second burn time for starters -az
            IgnitedPawns[IgnitedPawns.Length] = Victim;
        }
    }

    // calling parent class explode -az
    Super.Explode(HitLocation, HitNormal);
}



defaultproperties
{
    PickupClass=class'DH_Weapons.DH_SovietMolotovPickup'
    StaticMesh=StaticMesh'DH_Molotovs_stc.SovietMolotov_world' //TODO: Import bottle Static Mesh

    bBounce=false 

    // Sound
    ExplosionSoundRadius=300.0
    ExplosionSound(0)=Sound'DH_MolotovCocktail.explosion1'
    ExplosionSound(1)=Sound'DH_MolotovCocktail.explosion1'
    ExplosionSound(2)=Sound'DH_MolotovCocktail.explosion1'
    SurfaceHits(0)=Sound'DH_MolotovCocktail.explosion1' // EST_Default,
    SurfaceHits(1)=Sound'DH_MolotovCocktail.explosion1' // EST_Rock,
    SurfaceHits(2)=Sound'DH_MolotovCocktail.explosion1' // EST_Dirt,
    SurfaceHits(3)=Sound'DH_MolotovCocktail.explosion1' // EST_Metal,
    SurfaceHits(4)=Sound'DH_MolotovCocktail.explosion1' // EST_Wood,
    SurfaceHits(5)=Sound'DH_MolotovCocktail.explosion1' // EST_Plant,
    SurfaceHits(6)=Sound'DH_MolotovCocktail.explosion1' // EST_Flesh,
    SurfaceHits(7)=Sound'DH_MolotovCocktail.explosion1' // EST_Ice,
    SurfaceHits(8)=Sound'DH_MolotovCocktail.explosion1' // EST_Snow,
    SurfaceHits(9)=Sound'DH_MolotovCocktail.explosion1' // EST_Water,
    SurfaceHits(10)=Sound'DH_MolotovCocktail.explosion1' // EST_Glass,
    SurfaceHits(11)=Sound'DH_MolotovCocktail.explosion1' // EST_Gravel,
    SurfaceHits(12)=Sound'DH_MolotovCocktail.explosion1' // EST_Concrete,
    SurfaceHits(13)=Sound'DH_MolotovCocktail.explosion1' // EST_HollowWood,
    SurfaceHits(14)=Sound'DH_MolotovCocktail.explosion1' // EST_Mud,
    SurfaceHits(15)=Sound'DH_MolotovCocktail.explosion1' // EST_MetalArmor,
    SurfaceHits(16)=Sound'DH_MolotovCocktail.explosion1' // EST_Paper,
    SurfaceHits(17)=Sound'DH_MolotovCocktail.explosion1' // EST_Cloth,
    SurfaceHits(18)=Sound'DH_MolotovCocktail.explosion1' // EST_Rubber,
    SurfaceHits(19)=Sound'DH_MolotovCocktail.explosion1' // EST_Poop
}
