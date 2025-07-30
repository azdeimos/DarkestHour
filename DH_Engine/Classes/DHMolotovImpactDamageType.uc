//==============================================================================
// Darkest Hour: Europe '44-'45
// Copyright (c) Darklight Games.  All rights reserved.
//==============================================================================


// New damage type for Molotov impacts -az
class DHMolotovImpactDamageType extends ROWeaponDamageType
    abstract;

defaultproperties
{
    HUDIcon=Texture'DH_InterfaceArt_tex.deathicons.PlayerFireKill'
    bLocationalHit=false
    GibModifier=0.0
}
