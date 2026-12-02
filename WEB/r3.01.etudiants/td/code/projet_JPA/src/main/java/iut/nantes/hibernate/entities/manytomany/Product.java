package iut.nantes.hibernate.entities.manytomany;

import jakarta.persistence.*;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.Set;
@Entity(name = "manytomany")
@Table(name = "iut.nantes.hibernate.entities.manytomany.Product")
public class Product {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id ;
    private String nom;
    private Double prix;
    private  Integer quantite;

    @ManyToMany
    @JoinTable(
            name = "product_user",
            joinColumns = @JoinColumn(name = "product_id"),
            inverseJoinColumns = @JoinColumn(name = "user_id")
    )
    private Set<User> users = new HashSet<>();
//    public Product(){}

    public Product(String nom , Double prix , Integer quantite){
        this.prix = prix;
        this.quantite = quantite;
        this.nom = nom;
    }

    public void  addUser(User user){
        users.add(user);
        user.getProducts().add(this);
    }
    public Integer getId(){
        return id;
    }
    public String getName(){
        return this.nom;
    }
    public Double getPrice(){
        return this.prix;
    }


    public Set<User> getUsers(){
        return users;
    }

}
