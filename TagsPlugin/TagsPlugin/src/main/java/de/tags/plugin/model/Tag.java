package de.tags.plugin.model;
import java.util.List;
public class Tag {
    private final String id, name, displayName, material, permission;
    private final List<String> lore;
    public Tag(String id, String name, String displayName, List<String> lore, String material, String permission) {
        this.id=id; this.name=name; this.displayName=displayName;
        this.lore=lore; this.material=material; this.permission=permission;
    }
    public String getId()           { return id; }
    public String getName()         { return name; }
    public String getDisplayName()  { return displayName; }
    public List<String> getLore()   { return lore; }
    public String getMaterial()     { return material; }
    public String getPermission()   { return permission; }
}
