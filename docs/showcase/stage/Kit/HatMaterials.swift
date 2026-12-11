import AppKit
import SceneKit

private enum Shader {
  static let rim = """
  #pragma arguments
  float3 rimTint;
  float rimLevel;
  float rimPower;
  #pragma body
  float facing = saturate(dot(_surface.normal, _surface.view));
  _surface.emission.rgb += rimTint * rimLevel * pow(1.0 - facing, rimPower);
  """
  static let warm = """
  #pragma arguments
  float3 glowTint;
  float glowLevel;
  float reach;
  float boost;
  float saturation;
  #pragma body
  float3 warm = pow(max(glowTint, float3(0.0001)), float3(saturation)) * glowLevel * exp(-_surface.diffuseTexcoord.y / reach);
  _output.color.rgb = _surface.diffuse.rgb * (1.0 + warm * boost) + warm;
  """
  static let haze = """
  #pragma arguments
  float3 glowTint;
  float glowLevel;
  float fadeNear;
  float fadeFar;
  float saturation;
  float unit;
  #pragma body
  float fade = smoothstep(fadeNear * unit, fadeFar * unit, length(_surface.position));
  float core = _surface.diffuse.r;
  float3 colour = pow(max(glowTint, float3(0.0001)), float3(mix(saturation, 1.0, core)));
  _output.color.rgb = colour * core * glowLevel * fade;
  """
}

private func rimLit(_ material: SCNMaterial, _ look: Look, _ night: HatTokens.Night) {
  material.shaderModifiers = [.surface: Shader.rim]
  material.setValue(shaderColour(look.colour(night.rim)), forKey: "rimTint")
  material.setValue(0.0, forKey: "rimLevel")
  material.setValue(night.rimPower, forKey: "rimPower")
}

func hatFelt(_ plate: HatPlate, _ felt: HatTokens.Felt, _ night: HatTokens.Night, _ look: Look, anisotropy: Double) -> SCNMaterial {
  let material = SCNMaterial()
  material.lightingModel = .physicallyBased
  material.diffuse.contents = plate.colour
  material.roughness.contents = plate.roughness
  material.normal.contents = plate.normal
  material.emission.contents = plate.glow
  material.emission.intensity = 0
  for property in [material.diffuse, material.roughness, material.normal, material.emission] {
    property.wrapS = .repeat
    property.mipFilter = .linear
    property.maxAnisotropy = CGFloat(anisotropy)
  }
  rimLit(material, look, night)
  return material
}

func hatCord(_ look: Look, _ ropes: HatTokens.Ropes, _ night: HatTokens.Night) -> SCNMaterial {
  let material = matte(look.colour(ropes.colour), roughness: ropes.roughness)
  material.emission.contents = look.colour(ropes.colour)
  material.emission.intensity = 0
  rimLit(material, look, night)
  return material
}

func hatLining(_ image: CGImage, reach: Double, boost: Double, saturation: Double, anisotropy: Double) -> SCNMaterial {
  let material = lit(image)
  material.diffuse.wrapS = .repeat
  material.diffuse.mipFilter = .linear
  material.diffuse.maxAnisotropy = CGFloat(anisotropy)
  material.shaderModifiers = [.fragment: Shader.warm]
  material.setValue(reach, forKey: "reach")
  material.setValue(boost, forKey: "boost")
  material.setValue(saturation, forKey: "saturation")
  material.setValue(0.0, forKey: "glowLevel")
  material.setValue(shaderColour(.black), forKey: "glowTint")
  return material
}

func hatHaze(_ image: CGImage, near: Double, far: Double, saturation: Double) -> SCNMaterial {
  let material = lit(image)
  material.setValue(saturation, forKey: "saturation")
  material.setValue(1.0, forKey: "unit")
  material.setValue(near, forKey: "fadeNear")
  material.setValue(far, forKey: "fadeFar")
  material.blendMode = .add
  material.writesToDepthBuffer = false
  material.isDoubleSided = true
  material.shaderModifiers = [.fragment: Shader.haze]
  material.setValue(0.0, forKey: "glowLevel")
  material.setValue(shaderColour(.black), forKey: "glowTint")
  return material
}
