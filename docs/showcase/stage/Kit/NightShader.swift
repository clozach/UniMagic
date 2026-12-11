import SceneKit

enum NightShader {
  static let night = "moodNight"
  static let glow = """
  #pragma arguments
  float moodNight;
  #pragma body
  _surface.emission.rgb *= moodNight;
  """
  static let ink = """
  #pragma arguments
  float moodNight;
  float3 dayInk;
  float3 nightInk;
  #pragma body
  _output.color.rgb = mix(dayInk, nightInk, moodNight) * _output.color.a;
  """
}

func moodAware(_ material: SCNMaterial, entry: SCNShaderModifierEntryPoint, body: String) {
  material.shaderModifiers = [entry: body]
  material.setValue(0.0, forKey: NightShader.night)
}

func nightfall(_ materials: [SCNMaterial]) -> (Double) -> Void {
  { night in materials.forEach { $0.setValue(night, forKey: NightShader.night) } }
}
