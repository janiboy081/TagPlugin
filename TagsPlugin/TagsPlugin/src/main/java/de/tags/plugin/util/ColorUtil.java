package de.tags.plugin.util;
import org.bukkit.Material;
import java.util.*;
public class ColorUtil {
    public static String colorize(String text) {
        if (text == null) return "";
        return text.replace("&", "\u00a7");
    }
    public static final Map<String, ColorEntry> COLORS = new LinkedHashMap<>();
    static {
        COLORS.put("&a", new ColorEntry("&aGruen",       Material.LIME_DYE));
        COLORS.put("&2", new ColorEntry("&2Dunkelgruen", Material.GREEN_DYE));
        COLORS.put("&b", new ColorEntry("&bAquamarin",   Material.CYAN_DYE));
        COLORS.put("&3", new ColorEntry("&3Tuerkis",     Material.LIGHT_BLUE_DYE));
        COLORS.put("&9", new ColorEntry("&9Blau",        Material.BLUE_DYE));
        COLORS.put("&1", new ColorEntry("&1Dunkelblau",  Material.LAPIS_LAZULI));
        COLORS.put("&d", new ColorEntry("&dRosa",        Material.PINK_DYE));
        COLORS.put("&5", new ColorEntry("&5Lila",        Material.PURPLE_DYE));
        COLORS.put("&e", new ColorEntry("&eGelb",        Material.YELLOW_DYE));
        COLORS.put("&6", new ColorEntry("&6Gold",        Material.ORANGE_DYE));
        COLORS.put("&c", new ColorEntry("&cRot",         Material.RED_DYE));
        COLORS.put("&4", new ColorEntry("&4Dunkelrot",   Material.BEETROOT));
        COLORS.put("&f", new ColorEntry("&fWeiss",       Material.BONE_MEAL));
        COLORS.put("&7", new ColorEntry("&7Grau",        Material.LIGHT_GRAY_DYE));
        COLORS.put("&8", new ColorEntry("&8Dunkelgrau",  Material.GRAY_DYE));
        COLORS.put("&0", new ColorEntry("&0Schwarz",     Material.INK_SAC));
    }
    public record ColorEntry(String displayName, Material material) {}
}
